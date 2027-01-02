module Evergreen.Migrate.V65 exposing (model)

{-| How a Model saved by version 64 becomes one of version 65 (changed: AtChat.MicrophoneState, Install.Types.UiId, Main.Model, Microphone.Microphone, UiId.UiId).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V65.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 65 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V59.Aac, Evergreen.V64.About.Types, Evergreen.V60.AppList, Evergreen.V64.AsciiCollab, Evergreen.V64.AsciiCollab.Cursor, Evergreen.V64.AsciiCollab.LocalGrid, Evergreen.V64.AsciiCollab.Types, Evergreen.V59.AtChat.BackendMsgLog, Evergreen.V59.AtChat.ChannelDescription, Evergreen.V59.AtChat.ChannelName, Evergreen.V59.AtChat.CssPixels, Evergreen.V64.AtChat.CustomEmoji, Evergreen.V59.AtChat.Discord, Evergreen.V59.AtChat.DiscordUserData, Evergreen.V59.AtChat.Effect.Http, Evergreen.V59.AtChat.Effect.Lamdera, Evergreen.V59.AtChat.Effect.Time, Evergreen.V59.AtChat.Effect.Websocket, Evergreen.V59.AtChat.EmailAddress, Evergreen.V64.AtChat.Embed, Evergreen.V59.AtChat.Encryption, Evergreen.V59.AtChat.FileName, Evergreen.V64.AtChat.FileStatus, Evergreen.V59.AtChat.GuildName, Evergreen.V59.AtChat.IdArray, Evergreen.V59.AtChat.Local, Evergreen.V59.AtChat.MembersAndOwner, Evergreen.V59.AtChat.PersonName, Evergreen.V59.AtChat.Ports, Evergreen.V59.AtChat.Postmark, Evergreen.V59.AtChat.Range, Evergreen.V59.AtChat.SafeFloat, Evergreen.V59.AtChat.SecretId, Evergreen.V59.AtChat.SessionIdHash, Evergreen.V59.AtChat.Slack, Evergreen.V64.AtChat.Sticker, Evergreen.V59.AtChat.TimeInMinutes, Evergreen.V64.AtChat.Types, Evergreen.V59.AtChat.UInt64, Evergreen.V59.AtChat.Url, Evergreen.V59.AtChat.UserAgent, Evergreen.V59.AtChat.UserColor, Evergreen.V59.AtChat.X25519, Evergreen.V63.Atlas, Evergreen.V63.Audio, Evergreen.V63.Audio.SourceId, Evergreen.V63.AudioFile, Evergreen.V64.Blogs, Evergreen.V63.Blogs.PostId, Evergreen.V64.Blogs.Types, Evergreen.V64.Bluesky, Evergreen.V63.Bluesky.Api, Evergreen.V63.Bluesky.Did, Evergreen.V63.Bluesky.PostUri, Evergreen.V64.Bluesky.Types, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V64.Button, Evergreen.V64.Calculator, Evergreen.V64.Calculator.Types, Evergreen.V63.Calendar, Evergreen.V61.Calendar.ICal, Evergreen.V63.Calendar.LinkId, Evergreen.V64.Calendar.Types, Evergreen.V61.Calendar.Zone, Evergreen.V64.Chess, Evergreen.V63.Chess.Api, Evergreen.V64.Chess.Board, Evergreen.V59.Chess.Bot, Evergreen.V63.Chess.Computer, Evergreen.V63.Chess.GameId, Evergreen.V63.Chess.History, Evergreen.V59.Chess.Rules, Evergreen.V59.Chess.Sounds, Evergreen.V59.Chess.Stream, Evergreen.V64.Chess.Types, Evergreen.V63.Chess.UserId, Evergreen.V64.Code, Evergreen.V34.Code.Annotate, Evergreen.V60.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V60.Code.Module, Evergreen.V63.Code.StashId, Evergreen.V64.Code.Types, Evergreen.V60.Code.Undo, Evergreen.V64.CodeEditor, Evergreen.V60.CodeEditor.Declarations, Evergreen.V60.CodeEditor.Document, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V60.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V60.Compiler.Parse.Declaration, Evergreen.V60.Compiler.Parse.Module, Evergreen.V64.Coord, Evergreen.V29.Data.Map, Evergreen.V64.DebugInfo.Types, Evergreen.V64.Display, Evergreen.V53.Drawing, Evergreen.V64.Editor.Types, Evergreen.V63.Effect, Evergreen.V29.ElmSyntax, Evergreen.V56.Elmboy, Evergreen.V64.Email, Evergreen.V63.Email.Imap, Evergreen.V64.Email.Types, Evergreen.V63.Email.Uid, Evergreen.V56.Emoji, Evergreen.V64.FilePicker.Types, Evergreen.V64.GameBoy, Evergreen.V57.GameBoy.Catalogue, Evergreen.V64.GameBoy.Types, Evergreen.V59.Generated.PackageSources, Evergreen.V63.Git.CommitHash, Evergreen.V64.Git.Types, Evergreen.V64.HackerNews, Evergreen.V64.HackerNews.Types, Evergreen.V46.HostMessage, Evergreen.V64.Image, Evergreen.V60.Inspect, Evergreen.V60.Interpreter.Machine, Evergreen.V60.Interpreter.Program, Evergreen.V64.Interpreter.Shims, Evergreen.V60.Interpreter.Syntax, Evergreen.V60.Interpreter.Types, Evergreen.V57.Layout, Evergreen.V64.LiveVideo, Evergreen.V64.MediaViewer, Evergreen.V64.MediaViewer.Types, Evergreen.V64.MediaViewer.Videos, Evergreen.V64.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V64.MidiViewer.Types, Evergreen.V57.ModelViewer, Evergreen.V64.ModelViewer.Types, Evergreen.V56.Mp3, Evergreen.V61.Mp4, Evergreen.V61.MsgHistory, Evergreen.V63.Music, Evergreen.V56.Music.Archive, Evergreen.V63.Music.SongId, Evergreen.V64.Music.Types, Evergreen.V64.Network, Evergreen.V29.Network.Ipv4, Evergreen.V64.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V64.News.Types, Evergreen.V59.Nonempty, Evergreen.V52.NonemptyArray, Evergreen.V59.NonemptyDict, Evergreen.V59.NonemptySet, Evergreen.V59.NonemptyString, Evergreen.V58.Notifications, Evergreen.V59.OneOrGreater, Evergreen.V62.Opus, Evergreen.V64.Opus.Encoder, Evergreen.V64.Paint, Evergreen.V64.Paint.Types, Evergreen.V56.PictureInfo, Evergreen.V64.Reddit, Evergreen.V64.Reddit.Api, Evergreen.V63.Reddit.CommentId, Evergreen.V63.Reddit.PostId, Evergreen.V64.Reddit.Types, Evergreen.V64.Replay, Evergreen.V64.Replay.Stepper, Evergreen.V64.Replay.Types, Evergreen.V60.Rules.Ast, Evergreen.V62.Rules.Config, Evergreen.V62.Rules.Halts, Evergreen.V62.Rules.Halts.SizeChange, Evergreen.V60.Rules.OnlyOwnUiIds, Evergreen.V60.Rules.Project, Evergreen.V60.Rules.QualifiedImports, Evergreen.V62.Rules.Run, Evergreen.V64.SavedPictures, Evergreen.V57.SoundVolume, Evergreen.V58.SourceCode, Evergreen.V56.Spreadsheet, Evergreen.V64.Spreadsheet.Types, Evergreen.V64.Sprite, Evergreen.V58.Sprites, Evergreen.V56.StartupSound, Evergreen.V64.Streamed, Evergreen.V63.Syncthing, Evergreen.V63.Syncthing.DeviceId, Evergreen.V63.Syncthing.FolderId, Evergreen.V56.Syncthing.Protobuf, Evergreen.V63.Syncthing.Protocol, Evergreen.V64.Syncthing.Types, Evergreen.V64.TextInput, Evergreen.V64.TextInputMultiline, Evergreen.V57.TicTacToe, Evergreen.V64.TicTacToe.Types, Evergreen.V62.TypeCheck, Evergreen.V60.TypeCheck.Changes, Evergreen.V62.TypeCheck.Run, Evergreen.V62.TypeCheck.Saved, Evergreen.V64.Ui, Evergreen.V54.Units, Evergreen.V64.VectorEditor, Evergreen.V49.VectorEditor.Fill, Evergreen.V64.VectorEditor.Types, Evergreen.V64.VideoFile, Evergreen.V64.VideoFile.FileId, Evergreen.V64.VideoStream, Evergreen.V61.Vorbis, Evergreen.V63.Weather, Evergreen.V64.Weather.Types, Evergreen.V64.WebViewer, Evergreen.V64.WebViewer.Picture, Evergreen.V64.WebViewer.Types, Evergreen.V64.Wikipedia, Evergreen.V56.Wikipedia.Api, Evergreen.V64.Wikipedia.Types, Evergreen.V62.Workers, Evergreen.V64.WorldMap, Evergreen.V59.WorldMap.Api, Evergreen.V64.WorldMap.Types, Evergreen.V61.Xm, Evergreen.V64.YouTube, Evergreen.V64.YouTube.Api, Evergreen.V63.YouTube.Bilibili, Evergreen.V63.YouTube.ChannelId, Evergreen.V64.YouTube.Player, Evergreen.V62.YouTube.Subtitles, Evergreen.V64.YouTube.Types, Evergreen.V63.YouTube.VideoId, Evergreen.V63.YouTube.Vimeo.
A function of version 65 can still be called as `Evergreen.V65.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Dict
import Evergreen.V59.AtChat.Call
import Evergreen.V59.AtChat.DmChannelId
import Evergreen.V59.AtChat.Emoji
import Evergreen.V59.AtChat.Encryption
import Evergreen.V59.AtChat.Go
import Evergreen.V59.AtChat.Id
import Evergreen.V59.AtChat.IdArray
import Evergreen.V59.AtChat.Local
import Evergreen.V59.AtChat.Log
import Evergreen.V59.AtChat.MembersAndOwner
import Evergreen.V59.AtChat.MuteSettings
import Evergreen.V59.AtChat.Pagination
import Evergreen.V59.AtChat.PeerToPeer
import Evergreen.V59.AtChat.SecretId
import Evergreen.V59.AtChat.TextEditor
import Evergreen.V59.AtChat.ToBackendLog
import Evergreen.V59.AtChat.VisibleMessages
import Evergreen.V59.Nonempty
import Evergreen.V59.NonemptyDict
import Evergreen.V59.NonemptySet
import Evergreen.V63.ImageCache
import Evergreen.V64.AtChat
import Evergreen.V64.AtChat.DmChannel
import Evergreen.V64.AtChat.Drawing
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
import Evergreen.V64.AtChat.Thread
import Evergreen.V64.AtChat.User
import Evergreen.V64.AtChat.UserSession
import Evergreen.V64.AtChat.WordSpellingGame
import Evergreen.V64.FilePicker
import Evergreen.V64.Install
import Evergreen.V64.Install.Types
import Evergreen.V64.Main
import Evergreen.V64.Microphone
import Evergreen.V64.PictureZoom
import Evergreen.V64.Ui
import Evergreen.V64.UiId
import Evergreen.V65.AtChat
import Evergreen.V65.AtChat.Call
import Evergreen.V65.AtChat.DmChannel
import Evergreen.V65.AtChat.DmChannelId
import Evergreen.V65.AtChat.Drawing
import Evergreen.V65.AtChat.Emoji
import Evergreen.V65.AtChat.Game
import Evergreen.V65.AtChat.Go
import Evergreen.V65.AtChat.Id
import Evergreen.V65.AtChat.LinkedAndOtherDiscordUsers
import Evergreen.V65.AtChat.LocalState
import Evergreen.V65.AtChat.Log
import Evergreen.V65.AtChat.Message
import Evergreen.V65.AtChat.MessageArray
import Evergreen.V65.AtChat.MuteSettings
import Evergreen.V65.AtChat.Pages.Admin
import Evergreen.V65.AtChat.Pagination
import Evergreen.V65.AtChat.PeerToPeer
import Evergreen.V65.AtChat.Protocol
import Evergreen.V65.AtChat.RichText
import Evergreen.V65.AtChat.SetViewing
import Evergreen.V65.AtChat.SheepGame
import Evergreen.V65.AtChat.TextEditor
import Evergreen.V65.AtChat.Thread
import Evergreen.V65.AtChat.ToBackendLog
import Evergreen.V65.AtChat.User
import Evergreen.V65.AtChat.UserSession
import Evergreen.V65.AtChat.VisibleMessages
import Evergreen.V65.AtChat.WordSpellingGame
import Evergreen.V65.FilePicker
import Evergreen.V65.ImageCache
import Evergreen.V65.Install
import Evergreen.V65.Install.Types
import Evergreen.V65.Main
import Evergreen.V65.Microphone
import Evergreen.V65.PictureZoom
import Evergreen.V65.UiId
import Quantity
import SeqDict
import SeqSet


model : Evergreen.V64.Main.Model -> Evergreen.V65.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V64.Main.Model -> Evergreen.V65.Main.Model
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
    , sleeps = old.sleeps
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
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , code = old.code
    , upgradingTo = old.upgradingTo
    , reflashNeeded = old.reflashNeeded
    , notifications = old.notifications
    , uiState = migrate_Ui_Model migrate_UiId_UiId old.uiState
    , showUiBorders = old.showUiBorders
    , uiSourceMap = old.uiSourceMap
    , mediaViewer = old.mediaViewer
    , install = migrate_Install_Model old.install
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
    , olderSoundDriver = True

    {- olderSoundDriver is new in version 65 -}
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
    , atChat = migrate_AtChat_Model old.atChat
    , replay = old.replay
    , msgHistory = old.msgHistory
    , calendar = old.calendar
    , youTube = old.youTube
    }


migrate_AtChat_Model : Evergreen.V64.AtChat.Model -> Evergreen.V65.AtChat.Model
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
    , call = Maybe.map migrate_AtChat_Call_CallId old.call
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


migrate_FilePicker_Model : Evergreen.V64.FilePicker.Model -> Evergreen.V65.FilePicker.Model
migrate_FilePicker_Model old =
    Maybe.map (\w3_r2 -> { for = migrate_UiId_App w3_r2.for, tab = w3_r2.tab }) old


migrate_ImageCache_ImageCache : Evergreen.V63.ImageCache.ImageCache -> Evergreen.V65.ImageCache.ImageCache
migrate_ImageCache_ImageCache old =
    Evergreen.V65.ImageCache.empty


migrate_Install_Model : Evergreen.V64.Install.Model -> Evergreen.V65.Install.Model
migrate_Install_Model old =
    { disks = Maybe.map (List.map migrate_Install_Types_Disk) old.disks
    , chosen = Maybe.map migrate_Install_Choice old.chosen
    , keepData = old.keepData
    , confirming = old.confirming
    , status = Maybe.map migrate_Install_Types_Status old.status
    }


migrate_Main_PowerAction : Evergreen.V64.Main.PowerAction -> Evergreen.V65.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V64.Main.PowerOff ->
            Evergreen.V65.Main.PowerOff

        Evergreen.V64.Main.Restart ->
            Evergreen.V65.Main.Restart


migrate_Main_ScreenCapture : Evergreen.V64.Main.ScreenCapture -> Evergreen.V65.Main.ScreenCapture
migrate_Main_ScreenCapture old =
    case old of
        Evergreen.V64.Main.PrintScreenHeld w3_x0 ->
            Evergreen.V65.Main.PrintScreenHeld w3_x0

        Evergreen.V64.Main.Recording w3_x0 ->
            Evergreen.V65.Main.Recording w3_x0


migrate_PictureZoom_Model : Evergreen.V64.PictureZoom.Model -> Evergreen.V65.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_Ui_LazyCache : Evergreen.V64.Ui.LazyCache old_id -> Evergreen.V64.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V64.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V64.Ui.Model old_id -> Evergreen.V64.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState = migrate_Ui_UiState migrate_id old.uiState
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_UiId_App : Evergreen.V64.UiId.App -> Evergreen.V65.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V64.UiId.AboutApp ->
            Evergreen.V65.UiId.AboutApp

        Evergreen.V64.UiId.NewsApp ->
            Evergreen.V65.UiId.NewsApp

        Evergreen.V64.UiId.HackerNewsApp ->
            Evergreen.V65.UiId.HackerNewsApp

        Evergreen.V64.UiId.EmailApp ->
            Evergreen.V65.UiId.EmailApp

        Evergreen.V64.UiId.WebViewerApp ->
            Evergreen.V65.UiId.WebViewerApp

        Evergreen.V64.UiId.AsciiCollabApp ->
            Evergreen.V65.UiId.AsciiCollabApp

        Evergreen.V64.UiId.CalculatorApp ->
            Evergreen.V65.UiId.CalculatorApp

        Evergreen.V64.UiId.TicTacToeApp ->
            Evergreen.V65.UiId.TicTacToeApp

        Evergreen.V64.UiId.PaintApp ->
            Evergreen.V65.UiId.PaintApp

        Evergreen.V64.UiId.VectorEditorApp ->
            Evergreen.V65.UiId.VectorEditorApp

        Evergreen.V64.UiId.EditorApp ->
            Evergreen.V65.UiId.EditorApp

        Evergreen.V64.UiId.CodeApp ->
            Evergreen.V65.UiId.CodeApp

        Evergreen.V64.UiId.MediaViewerApp ->
            Evergreen.V65.UiId.MediaViewerApp

        Evergreen.V64.UiId.InstallApp ->
            Evergreen.V65.UiId.InstallApp

        Evergreen.V64.UiId.GitApp ->
            Evergreen.V65.UiId.GitApp

        Evergreen.V64.UiId.ModelViewerApp ->
            Evergreen.V65.UiId.ModelViewerApp

        Evergreen.V64.UiId.MidiViewerApp ->
            Evergreen.V65.UiId.MidiViewerApp

        Evergreen.V64.UiId.DebugApp ->
            Evergreen.V65.UiId.DebugApp

        Evergreen.V64.UiId.NetworkApp ->
            Evergreen.V65.UiId.NetworkApp

        Evergreen.V64.UiId.WeatherApp ->
            Evergreen.V65.UiId.WeatherApp

        Evergreen.V64.UiId.ChessApp ->
            Evergreen.V65.UiId.ChessApp

        Evergreen.V64.UiId.BlueskyApp ->
            Evergreen.V65.UiId.BlueskyApp

        Evergreen.V64.UiId.BlogsApp ->
            Evergreen.V65.UiId.BlogsApp

        Evergreen.V64.UiId.RedditApp ->
            Evergreen.V65.UiId.RedditApp

        Evergreen.V64.UiId.GameBoyApp ->
            Evergreen.V65.UiId.GameBoyApp

        Evergreen.V64.UiId.WorldMapApp ->
            Evergreen.V65.UiId.WorldMapApp

        Evergreen.V64.UiId.WikipediaApp ->
            Evergreen.V65.UiId.WikipediaApp

        Evergreen.V64.UiId.MusicApp ->
            Evergreen.V65.UiId.MusicApp

        Evergreen.V64.UiId.SpreadsheetApp ->
            Evergreen.V65.UiId.SpreadsheetApp

        Evergreen.V64.UiId.SyncthingApp ->
            Evergreen.V65.UiId.SyncthingApp

        Evergreen.V64.UiId.AtChatApp ->
            Evergreen.V65.UiId.AtChatApp

        Evergreen.V64.UiId.CalendarApp ->
            Evergreen.V65.UiId.CalendarApp

        Evergreen.V64.UiId.YouTubeApp ->
            Evergreen.V65.UiId.YouTubeApp


migrate_UiId_UiId : Evergreen.V64.UiId.UiId -> Evergreen.V65.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V64.UiId.DebugInfo w3_x0 ->
            Evergreen.V65.UiId.DebugInfo w3_x0

        Evergreen.V64.UiId.About w3_x0 ->
            Evergreen.V65.UiId.About w3_x0

        Evergreen.V64.UiId.Editor w3_x0 ->
            Evergreen.V65.UiId.Editor w3_x0

        Evergreen.V64.UiId.Weather w3_x0 ->
            Evergreen.V65.UiId.Weather w3_x0

        Evergreen.V64.UiId.PowerOffButton ->
            Evergreen.V65.UiId.PowerOffButton

        Evergreen.V64.UiId.RestartButton ->
            Evergreen.V65.UiId.RestartButton

        Evergreen.V64.UiId.ConfirmPowerButton ->
            Evergreen.V65.UiId.ConfirmPowerButton

        Evergreen.V64.UiId.CancelPowerButton ->
            Evergreen.V65.UiId.CancelPowerButton

        Evergreen.V64.UiId.RetryJobButton w3_x0 ->
            Evergreen.V65.UiId.RetryJobButton w3_x0

        Evergreen.V64.UiId.StopJobButton w3_x0 ->
            Evergreen.V65.UiId.StopJobButton w3_x0

        Evergreen.V64.UiId.NotificationButton w3_x0 ->
            Evergreen.V65.UiId.NotificationButton w3_x0

        Evergreen.V64.UiId.BrightnessDownButton ->
            Evergreen.V65.UiId.BrightnessDownButton

        Evergreen.V64.UiId.BrightnessUpButton ->
            Evergreen.V65.UiId.BrightnessUpButton

        Evergreen.V64.UiId.VolumeDownButton ->
            Evergreen.V65.UiId.VolumeDownButton

        Evergreen.V64.UiId.VolumeUpButton ->
            Evergreen.V65.UiId.VolumeUpButton

        Evergreen.V64.UiId.MuteButton ->
            Evergreen.V65.UiId.MuteButton

        Evergreen.V64.UiId.TestSoundButton ->
            Evergreen.V65.UiId.TestSoundButton

        Evergreen.V64.UiId.Network w3_x0 ->
            Evergreen.V65.UiId.Network w3_x0

        Evergreen.V64.UiId.Calculator w3_x0 ->
            Evergreen.V65.UiId.Calculator w3_x0

        Evergreen.V64.UiId.TicTacToe w3_x0 ->
            Evergreen.V65.UiId.TicTacToe w3_x0

        Evergreen.V64.UiId.Paint w3_x0 ->
            Evergreen.V65.UiId.Paint w3_x0

        Evergreen.V64.UiId.Code w3_x0 ->
            Evergreen.V65.UiId.Code w3_x0

        Evergreen.V64.UiId.News w3_x0 ->
            Evergreen.V65.UiId.News w3_x0

        Evergreen.V64.UiId.HackerNews w3_x0 ->
            Evergreen.V65.UiId.HackerNews w3_x0

        Evergreen.V64.UiId.AsciiCollab w3_x0 ->
            Evergreen.V65.UiId.AsciiCollab w3_x0

        Evergreen.V64.UiId.Email w3_x0 ->
            Evergreen.V65.UiId.Email w3_x0

        Evergreen.V64.UiId.WebViewer w3_x0 ->
            Evergreen.V65.UiId.WebViewer w3_x0

        Evergreen.V64.UiId.MediaViewer w3_x0 ->
            Evergreen.V65.UiId.MediaViewer w3_x0

        Evergreen.V64.UiId.Install w3_x0 ->
            Evergreen.V65.UiId.Install (migrate_Install_Types_UiId w3_x0)

        Evergreen.V64.UiId.Git w3_x0 ->
            Evergreen.V65.UiId.Git w3_x0

        Evergreen.V64.UiId.ModelViewer w3_x0 ->
            Evergreen.V65.UiId.ModelViewer w3_x0

        Evergreen.V64.UiId.MidiViewer w3_x0 ->
            Evergreen.V65.UiId.MidiViewer w3_x0

        Evergreen.V64.UiId.VectorEditor w3_x0 ->
            Evergreen.V65.UiId.VectorEditor w3_x0

        Evergreen.V64.UiId.Chess w3_x0 ->
            Evergreen.V65.UiId.Chess w3_x0

        Evergreen.V64.UiId.Bluesky w3_x0 ->
            Evergreen.V65.UiId.Bluesky w3_x0

        Evergreen.V64.UiId.Blogs w3_x0 ->
            Evergreen.V65.UiId.Blogs w3_x0

        Evergreen.V64.UiId.Reddit w3_x0 ->
            Evergreen.V65.UiId.Reddit w3_x0

        Evergreen.V64.UiId.GameBoy w3_x0 ->
            Evergreen.V65.UiId.GameBoy w3_x0

        Evergreen.V64.UiId.WorldMap w3_x0 ->
            Evergreen.V65.UiId.WorldMap w3_x0

        Evergreen.V64.UiId.Wikipedia w3_x0 ->
            Evergreen.V65.UiId.Wikipedia w3_x0

        Evergreen.V64.UiId.Music w3_x0 ->
            Evergreen.V65.UiId.Music w3_x0

        Evergreen.V64.UiId.Spreadsheet w3_x0 ->
            Evergreen.V65.UiId.Spreadsheet w3_x0

        Evergreen.V64.UiId.Syncthing w3_x0 ->
            Evergreen.V65.UiId.Syncthing w3_x0

        Evergreen.V64.UiId.AtChat w3_x0 ->
            Evergreen.V65.UiId.AtChat w3_x0

        Evergreen.V64.UiId.Replay w3_x0 ->
            Evergreen.V65.UiId.Replay w3_x0

        Evergreen.V64.UiId.Calendar w3_x0 ->
            Evergreen.V65.UiId.Calendar w3_x0

        Evergreen.V64.UiId.SaveablePicture w3_x0 ->
            Evergreen.V65.UiId.SaveablePicture w3_x0

        Evergreen.V64.UiId.SavePictureButton w3_x0 ->
            Evergreen.V65.UiId.SavePictureButton w3_x0

        Evergreen.V64.UiId.PictureZoomOverlay ->
            Evergreen.V65.UiId.PictureZoomOverlay

        Evergreen.V64.UiId.FilePicker w3_x0 ->
            Evergreen.V65.UiId.FilePicker w3_x0

        Evergreen.V64.UiId.YouTube w3_x0 ->
            Evergreen.V65.UiId.YouTube w3_x0

        Evergreen.V64.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V65.UiId.UiSourceMapLine w3_x0

        Evergreen.V64.UiId.Lazy w3_x0 ->
            Evergreen.V65.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V64.UiId.AppListOverlay ->
            Evergreen.V65.UiId.AppListOverlay

        Evergreen.V64.UiId.AppListStart w3_x0 ->
            Evergreen.V65.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V64.UiId.AppListPanel ->
            Evergreen.V65.UiId.AppListPanel

        Evergreen.V64.UiId.WindowCloseButton w3_x0 ->
            Evergreen.V65.UiId.WindowCloseButton (migrate_UiId_App w3_x0)

        Evergreen.V64.UiId.WindowMuteButton w3_x0 ->
            Evergreen.V65.UiId.WindowMuteButton (migrate_UiId_App w3_x0)

        Evergreen.V64.UiId.WindowVolumeSlider w3_x0 ->
            Evergreen.V65.UiId.WindowVolumeSlider (migrate_UiId_App w3_x0)

        Evergreen.V64.UiId.AppListChooseKey ->
            Evergreen.V65.UiId.AppListChooseKey

        Evergreen.V64.UiId.AppListText ->
            Evergreen.V65.UiId.AppListText


migrate_AtChat_CallVideoId : Evergreen.V64.AtChat.CallVideoId -> Evergreen.V65.AtChat.CallVideoId
migrate_AtChat_CallVideoId old =
    { sender = old.sender
    , source = migrate_AtChat_CallVideoSource old.source
    }


migrate_AtChat_Connection : Evergreen.V64.AtChat.Connection -> Evergreen.V65.AtChat.Connection
migrate_AtChat_Connection old =
    case old of
        Evergreen.V64.AtChat.Disconnected w3_x0 ->
            Evergreen.V65.AtChat.Disconnected w3_x0

        Evergreen.V64.AtChat.WaitingForId ->
            Evergreen.V65.AtChat.WaitingForId

        Evergreen.V64.AtChat.Connecting ->
            Evergreen.V65.AtChat.Connecting

        Evergreen.V64.AtChat.Connected ->
            Evergreen.V65.AtChat.Connected

        Evergreen.V64.AtChat.Outdated w3_x0 ->
            Evergreen.V65.AtChat.Outdated w3_x0


migrate_AtChat_Content : Evergreen.V64.AtChat.Content -> Evergreen.V65.AtChat.Content
migrate_AtChat_Content old =
    migrate_AtChat_Message_MessageContent migrate_AtChat_Id_Id migrate_AtChat_Id_Id old


migrate_AtChat_MicrophoneState : Evergreen.V64.AtChat.MicrophoneState -> Evergreen.V65.AtChat.MicrophoneState
migrate_AtChat_MicrophoneState old =
    case old of
        Evergreen.V64.AtChat.MicrophoneOff w3_x0 ->
            Evergreen.V65.AtChat.MicrophoneOff w3_x0

        Evergreen.V64.AtChat.MicrophoneOn w3_x0 ->
            Evergreen.V65.AtChat.MicrophoneOn
                ((\w3_r1 ->
                    { name = Nothing

                    {- name is new in version 65 -}
                    , input = migrate_Microphone_Microphone w3_r1.input
                    , encoder = w3_r1.encoder
                    , sent = w3_r1.sent
                    }
                 )
                    w3_x0
                )


migrate_AtChat_PictureState : Evergreen.V64.AtChat.PictureState -> Evergreen.V65.AtChat.PictureState
migrate_AtChat_PictureState old =
    case old of
        Evergreen.V64.AtChat.PictureLoading ->
            Evergreen.V65.AtChat.PictureLoading

        Evergreen.V64.AtChat.PictureLoaded w3_x0 ->
            Evergreen.V65.AtChat.PictureLoaded w3_x0

        Evergreen.V64.AtChat.PictureFailed ->
            Evergreen.V65.AtChat.PictureFailed


migrate_AtChat_State : Evergreen.V64.AtChat.State -> Evergreen.V65.AtChat.State
migrate_AtChat_State old =
    case old of
        Evergreen.V64.AtChat.CheckingLogin ->
            Evergreen.V65.AtChat.CheckingLogin

        Evergreen.V64.AtChat.LoginForm w3_x0 ->
            Evergreen.V65.AtChat.LoginForm (migrate_AtChat_LoginStep w3_x0)

        Evergreen.V64.AtChat.LoggedIn w3_x0 ->
            Evergreen.V65.AtChat.LoggedIn (migrate_AtChat_LoggedInData w3_x0)


migrate_AtChat_Call_CallId : Evergreen.V59.AtChat.Call.CallId -> Evergreen.V65.AtChat.Call.CallId
migrate_AtChat_Call_CallId old =
    case old of
        Evergreen.V59.AtChat.Call.DmRoomId w3_x0 ->
            Evergreen.V65.AtChat.Call.DmRoomId (migrate_AtChat_Id_Viewing_DmId w3_x0)

        Evergreen.V59.AtChat.Call.GuildRoomId w3_x0 ->
            Evergreen.V65.AtChat.Call.GuildRoomId (migrate_AtChat_Id_Viewing_ChannelId w3_x0)


migrate_Install_Choice : Evergreen.V64.Install.Choice -> Evergreen.V65.Install.Choice
migrate_Install_Choice old =
    case old of
        Evergreen.V64.Install.InstallOn w3_x0 w3_x1 ->
            Evergreen.V65.Install.InstallOn w3_x0 (migrate_Install_Types_Target w3_x1)

        Evergreen.V64.Install.UpdateOn w3_x0 ->
            Evergreen.V65.Install.UpdateOn w3_x0


migrate_Install_Types_Disk : Evergreen.V64.Install.Types.Disk -> Evergreen.V65.Install.Types.Disk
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


migrate_Install_Types_Status : Evergreen.V64.Install.Types.Status -> Evergreen.V65.Install.Types.Status
migrate_Install_Types_Status old =
    case old of
        Evergreen.V64.Install.Types.Running w3_x0 ->
            Evergreen.V65.Install.Types.Running w3_x0

        Evergreen.V64.Install.Types.Failed w3_x0 ->
            Evergreen.V65.Install.Types.Failed w3_x0

        Evergreen.V64.Install.Types.Installed w3_x0 ->
            Evergreen.V65.Install.Types.Installed w3_x0


migrate_PictureZoom_Zoom : Evergreen.V64.PictureZoom.Zoom -> Evergreen.V65.PictureZoom.Zoom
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


migrate_Ui_UiState : (old_id -> new_id) -> Evergreen.V64.Ui.UiState old_id -> Evergreen.V64.Ui.UiState new_id
migrate_Ui_UiState migrate_id old =
    case old of
        Evergreen.V64.Ui.UiState w3_x0 ->
            Evergreen.V64.Ui.UiState
                (SeqDict.fromList
                    (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, w3_p1_v )) (SeqDict.toList w3_x0))
                )


migrate_Install_Types_UiId : Evergreen.V64.Install.Types.UiId -> Evergreen.V65.Install.Types.UiId
migrate_Install_Types_UiId old =
    case old of
        Evergreen.V64.Install.Types.AppFrame ->
            Evergreen.V65.Install.Types.AppFrame

        Evergreen.V64.Install.Types.RefreshButton ->
            Evergreen.V65.Install.Types.RefreshButton

        Evergreen.V64.Install.Types.RegionButton w3_x0 w3_x1 ->
            Evergreen.V65.Install.Types.RegionButton w3_x0 w3_x1

        Evergreen.V64.Install.Types.WholeDiskButton w3_x0 ->
            Evergreen.V65.Install.Types.WholeDiskButton w3_x0

        Evergreen.V64.Install.Types.UpdateButton w3_x0 ->
            Evergreen.V65.Install.Types.UpdateButton w3_x0

        Evergreen.V64.Install.Types.KeepDataButton ->
            Evergreen.V65.Install.Types.KeepDataButton

        Evergreen.V64.Install.Types.InstallButton ->
            Evergreen.V65.Install.Types.InstallButton

        Evergreen.V64.Install.Types.ConfirmButton ->
            Evergreen.V65.Install.Types.ConfirmButton

        Evergreen.V64.Install.Types.CancelButton ->
            Evergreen.V65.Install.Types.CancelButton

        Evergreen.V64.Install.Types.DoneButton ->
            Evergreen.V65.Install.Types.DoneButton

        Evergreen.V64.Install.Types.ListViewport ->
            Evergreen.V65.Install.Types.ListViewport


migrate_UiId_LazyKey : Evergreen.V64.UiId.LazyKey -> Evergreen.V65.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V64.UiId.Restored ->
            Evergreen.V65.UiId.Restored


migrate_AtChat_CallVideoSource : Evergreen.V64.AtChat.CallVideoSource -> Evergreen.V65.AtChat.CallVideoSource
migrate_AtChat_CallVideoSource old =
    case old of
        Evergreen.V64.AtChat.Camera ->
            Evergreen.V65.AtChat.Camera

        Evergreen.V64.AtChat.Screen ->
            Evergreen.V65.AtChat.Screen


migrate_AtChat_Id_Id : Evergreen.V59.AtChat.Id.Id old_a -> Evergreen.V65.AtChat.Id.Id new_a
migrate_AtChat_Id_Id old =
    case old of
        Evergreen.V59.AtChat.Id.Id w3_x0 ->
            Evergreen.V65.AtChat.Id.Id w3_x0


migrate_AtChat_Message_MessageContent :
    (old_userId -> new_userId)
    -> (old_channelId -> new_channelId)
    -> Evergreen.V64.AtChat.Message.MessageContent old_userId old_channelId
    -> Evergreen.V65.AtChat.Message.MessageContent new_userId new_channelId
migrate_AtChat_Message_MessageContent migrate_userId migrate_channelId old =
    { content =
        migrate_Nonempty_Nonempty
            (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId)
            old.content
    , embeds = old.embeds
    , attachedFiles =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                (SeqDict.toList old.attachedFiles)
            )
    }


migrate_Microphone_Microphone : Evergreen.V64.Microphone.Microphone -> Evergreen.V65.Microphone.Microphone
migrate_Microphone_Microphone old =
    { gain = old.gain
    , last = old.last
    , noise = 0.2

    {- noise is new in version 65 -}
    , loudness = 1

    {- loudness is new in version 65 -}
    }


migrate_AtChat_LoggedInData : Evergreen.V64.AtChat.LoggedInData -> Evergreen.V65.AtChat.LoggedInData
migrate_AtChat_LoggedInData old =
    { local = migrate_AtChat_Local_Local migrate_AtChat_Protocol_LocalMsg migrate_AtChat_LocalState_LocalState old.local
    , selected = Maybe.map migrate_AtChat_Id_GuildOrDmId old.selected
    , thread = Maybe.map migrate_AtChat_Id_Id old.thread
    , composing = migrate_AtChat_Composing old.composing
    , attachments = SeqDict.map (\_ -> migrate_AtChat_Attachment) old.attachments
    , calls =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Call_CallId w3_p1_k, migrate_AtChat_CallPeers w3_p1_v ))
                (SeqDict.toList old.calls)
            )
    }


migrate_AtChat_LoginStep : Evergreen.V64.AtChat.LoginStep -> Evergreen.V65.AtChat.LoginStep
migrate_AtChat_LoginStep old =
    case old of
        Evergreen.V64.AtChat.EnterEmail w3_x0 ->
            Evergreen.V65.AtChat.EnterEmail w3_x0

        Evergreen.V64.AtChat.EnterCode w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.EnterCode w3_x0 w3_x1

        Evergreen.V64.AtChat.EnterTwoFactorCode w3_x0 ->
            Evergreen.V65.AtChat.EnterTwoFactorCode w3_x0

        Evergreen.V64.AtChat.EnterName w3_x0 ->
            Evergreen.V65.AtChat.EnterName w3_x0


migrate_AtChat_Id_Viewing_ChannelId :
    Evergreen.V59.AtChat.Id.Viewing_ChannelId
    -> Evergreen.V65.AtChat.Id.Viewing_ChannelId
migrate_AtChat_Id_Viewing_ChannelId old =
    { guildId = migrate_AtChat_Id_Id old.guildId
    , channelId = migrate_AtChat_Id_Id old.channelId
    }


migrate_AtChat_Id_Viewing_DmId : Evergreen.V59.AtChat.Id.Viewing_DmId -> Evergreen.V65.AtChat.Id.Viewing_DmId
migrate_AtChat_Id_Viewing_DmId old =
    { otherUserId = migrate_AtChat_Id_Id old.otherUserId
    }


migrate_Install_Types_Target : Evergreen.V64.Install.Types.Target -> Evergreen.V65.Install.Types.Target
migrate_Install_Types_Target old =
    case old of
        Evergreen.V64.Install.Types.FreeSpace w3_x0 ->
            Evergreen.V65.Install.Types.FreeSpace w3_x0

        Evergreen.V64.Install.Types.InPartition w3_x0 ->
            Evergreen.V65.Install.Types.InPartition w3_x0

        Evergreen.V64.Install.Types.WholeDisk ->
            Evergreen.V65.Install.Types.WholeDisk


migrate_Install_Types_Region : Evergreen.V64.Install.Types.Region -> Evergreen.V65.Install.Types.Region
migrate_Install_Types_Region old =
    { start = old.start
    , bytes = old.bytes
    , partition = Maybe.map migrate_Install_Types_Partition old.partition
    }


migrate_Install_Types_Table : Evergreen.V64.Install.Types.Table -> Evergreen.V65.Install.Types.Table
migrate_Install_Types_Table old =
    case old of
        Evergreen.V64.Install.Types.Gpt ->
            Evergreen.V65.Install.Types.Gpt

        Evergreen.V64.Install.Types.Mbr ->
            Evergreen.V65.Install.Types.Mbr

        Evergreen.V64.Install.Types.NoTable ->
            Evergreen.V65.Install.Types.NoTable


migrate_PictureZoom_Leaving : Evergreen.V64.PictureZoom.Leaving -> Evergreen.V65.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V64.PictureZoom.Placement -> Evergreen.V65.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V64.PictureZoom.State -> Evergreen.V65.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V64.PictureZoom.Fetching w3_x0 ->
            Evergreen.V65.PictureZoom.Fetching w3_x0

        Evergreen.V64.PictureZoom.Decoding w3_x0 ->
            Evergreen.V65.PictureZoom.Decoding w3_x0

        Evergreen.V64.PictureZoom.Shown w3_x0 ->
            Evergreen.V65.PictureZoom.Shown w3_x0

        Evergreen.V64.PictureZoom.Failed ->
            Evergreen.V65.PictureZoom.Failed


migrate_AtChat_RichText_RichText :
    (old_userId -> new_userId)
    -> (old_channelId -> new_channelId)
    -> Evergreen.V64.AtChat.RichText.RichText old_userId old_channelId
    -> Evergreen.V65.AtChat.RichText.RichText new_userId new_channelId
migrate_AtChat_RichText_RichText migrate_userId migrate_channelId old =
    case old of
        Evergreen.V64.AtChat.RichText.UserMention w3_x0 ->
            Evergreen.V65.AtChat.RichText.UserMention (migrate_userId w3_x0)

        Evergreen.V64.AtChat.RichText.ChannelMention w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.RichText.ChannelMention
                (migrate_channelId w3_x0)
                (Maybe.map migrate_AtChat_Id_Id w3_x1)

        Evergreen.V64.AtChat.RichText.NormalText w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.RichText.NormalText w3_x0 w3_x1

        Evergreen.V64.AtChat.RichText.Bold w3_x0 ->
            Evergreen.V65.AtChat.RichText.Bold
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x0)

        Evergreen.V64.AtChat.RichText.Italic w3_x0 ->
            Evergreen.V65.AtChat.RichText.Italic
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x0)

        Evergreen.V64.AtChat.RichText.Underline w3_x0 ->
            Evergreen.V65.AtChat.RichText.Underline
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x0)

        Evergreen.V64.AtChat.RichText.Strikethrough w3_x0 ->
            Evergreen.V65.AtChat.RichText.Strikethrough
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x0)

        Evergreen.V64.AtChat.RichText.Spoiler w3_x0 ->
            Evergreen.V65.AtChat.RichText.Spoiler
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x0)

        Evergreen.V64.AtChat.RichText.BlockQuote w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.RichText.BlockQuote
                (migrate_AtChat_RichText_HasLeadingLineBreak w3_x0)
                (List.map (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x1)

        Evergreen.V64.AtChat.RichText.Heading w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.RichText.Heading
                (migrate_AtChat_RichText_HeadingLevel w3_x0)
                (migrate_AtChat_RichText_HasLeadingLineBreak w3_x1)
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x2)

        Evergreen.V64.AtChat.RichText.Hyperlink w3_x0 ->
            Evergreen.V65.AtChat.RichText.Hyperlink w3_x0

        Evergreen.V64.AtChat.RichText.MarkdownLink w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.RichText.MarkdownLink w3_x0 w3_x1

        Evergreen.V64.AtChat.RichText.InlineCode w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.RichText.InlineCode w3_x0 w3_x1

        Evergreen.V64.AtChat.RichText.CodeBlock w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.RichText.CodeBlock (migrate_AtChat_RichText_Language w3_x0) w3_x1

        Evergreen.V64.AtChat.RichText.AttachedFile w3_x0 ->
            Evergreen.V65.AtChat.RichText.AttachedFile (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V64.AtChat.RichText.EscapedChar w3_x0 ->
            Evergreen.V65.AtChat.RichText.EscapedChar (migrate_AtChat_RichText_EscapedChar w3_x0)

        Evergreen.V64.AtChat.RichText.Sticker w3_x0 ->
            Evergreen.V65.AtChat.RichText.Sticker (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V64.AtChat.RichText.CustomEmoji w3_x0 ->
            Evergreen.V65.AtChat.RichText.CustomEmoji (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V64.AtChat.RichText.BulletPoint w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.RichText.BulletPoint
                (migrate_AtChat_RichText_HasLeadingLineBreak w3_x0)
                (migrate_Nonempty_Nonempty
                    (List.map (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId))
                    w3_x1
                )

        Evergreen.V64.AtChat.RichText.Timestamp w3_x0 ->
            Evergreen.V65.AtChat.RichText.Timestamp w3_x0


migrate_Nonempty_Nonempty :
    (old_a -> new_a)
    -> Evergreen.V59.Nonempty.Nonempty old_a
    -> Evergreen.V59.Nonempty.Nonempty new_a
migrate_Nonempty_Nonempty migrate_a old =
    case old of
        Evergreen.V59.Nonempty.Nonempty w3_x0 w3_x1 ->
            Evergreen.V59.Nonempty.Nonempty (migrate_a w3_x0) (List.map migrate_a w3_x1)


migrate_AtChat_Attachment : Evergreen.V64.AtChat.Attachment -> Evergreen.V65.AtChat.Attachment
migrate_AtChat_Attachment old =
    { name = old.name
    , mimeType = old.mimeType
    , size = old.size
    , imageSize = old.imageSize
    , key = old.key
    , upload = old.upload
    , state = migrate_AtChat_UploadState old.state
    }


migrate_AtChat_CallPeers : Evergreen.V64.AtChat.CallPeers -> Evergreen.V65.AtChat.CallPeers
migrate_AtChat_CallPeers old =
    SeqDict.fromList
        (List.map
            (\( w3_p1_k, w3_p1_v ) ->
                ( (\( w3_t2_0, w3_t2_1 ) -> ( migrate_AtChat_Id_Id w3_t2_0, w3_t2_1 )) w3_p1_k
                , migrate_AtChat_Call_RemoteCallData w3_p1_v
                )
            )
            (SeqDict.toList old)
        )


migrate_AtChat_Composing : Evergreen.V64.AtChat.Composing -> Evergreen.V65.AtChat.Composing
migrate_AtChat_Composing old =
    case old of
        Evergreen.V64.AtChat.NewMessage ->
            Evergreen.V65.AtChat.NewMessage

        Evergreen.V64.AtChat.ReplyingTo w3_x0 ->
            Evergreen.V65.AtChat.ReplyingTo w3_x0

        Evergreen.V64.AtChat.Editing w3_x0 ->
            Evergreen.V65.AtChat.Editing w3_x0

        Evergreen.V64.AtChat.ConfirmingDelete w3_x0 ->
            Evergreen.V65.AtChat.ConfirmingDelete w3_x0


migrate_AtChat_Id_GuildOrDmId : Evergreen.V59.AtChat.Id.GuildOrDmId -> Evergreen.V65.AtChat.Id.GuildOrDmId
migrate_AtChat_Id_GuildOrDmId old =
    case old of
        Evergreen.V59.AtChat.Id.GuildOrDmId_Guild w3_x0 ->
            Evergreen.V65.AtChat.Id.GuildOrDmId_Guild (migrate_AtChat_Id_Viewing_ChannelId w3_x0)

        Evergreen.V59.AtChat.Id.GuildOrDmId_Dm w3_x0 ->
            Evergreen.V65.AtChat.Id.GuildOrDmId_Dm (migrate_AtChat_Id_Viewing_DmId w3_x0)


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
    Evergreen.V64.AtChat.LocalState.LocalState
    -> Evergreen.V65.AtChat.LocalState.LocalState
migrate_AtChat_LocalState_LocalState old =
    { adminData = migrate_AtChat_LocalState_AdminStatus old.adminData
    , guilds =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_LocalState_FrontendGuild w3_p1_v )
                )
                (SeqDict.toList old.guilds)
            )
    , discordGuilds = SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordFrontendGuild) old.discordGuilds
    , dmChannels =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_DmChannel_FrontendDmChannel w3_p1_v )
                )
                (SeqDict.toList old.dmChannels)
            )
    , discordDmChannels = SeqDict.map (\_ -> migrate_AtChat_DmChannel_DiscordFrontendDmChannel) old.discordDmChannels
    , slackWorkspaces = SeqDict.map (\_ -> migrate_AtChat_LocalState_SlackFrontendWorkspace) old.slackWorkspaces
    , slackDmChannels = SeqDict.map (\_ -> migrate_AtChat_LocalState_SlackFrontendDmChannel) old.slackDmChannels
    , joinGuildError = Maybe.map migrate_AtChat_LocalState_JoinGuildError old.joinGuildError
    , localUser = migrate_AtChat_User_LocalUser old.localUser
    , otherSessions = SeqDict.map (\_ -> migrate_AtChat_UserSession_FrontendUserSession) old.otherSessions
    , publicVapidKey = old.publicVapidKey
    , textEditor = migrate_AtChat_TextEditor_LocalState old.textEditor
    }


migrate_AtChat_Protocol_LocalMsg : Evergreen.V64.AtChat.Protocol.LocalMsg -> Evergreen.V65.AtChat.Protocol.LocalMsg
migrate_AtChat_Protocol_LocalMsg old =
    case old of
        Evergreen.V64.AtChat.Protocol.LocalChange w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.LocalChange
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Protocol_LocalChange w3_x1)

        Evergreen.V64.AtChat.Protocol.ServerChange w3_x0 ->
            Evergreen.V65.AtChat.Protocol.ServerChange (migrate_AtChat_Protocol_ServerChange w3_x0)


migrate_Install_Types_Partition : Evergreen.V64.Install.Types.Partition -> Evergreen.V65.Install.Types.Partition
migrate_Install_Types_Partition old =
    { number = old.number
    , name = old.name
    , contents = migrate_Install_Types_Contents old.contents
    }


migrate_AtChat_RichText_EscapedChar :
    Evergreen.V64.AtChat.RichText.EscapedChar
    -> Evergreen.V65.AtChat.RichText.EscapedChar
migrate_AtChat_RichText_EscapedChar old =
    case old of
        Evergreen.V64.AtChat.RichText.EscapedSquareBracket ->
            Evergreen.V65.AtChat.RichText.EscapedSquareBracket

        Evergreen.V64.AtChat.RichText.EscapedBackslash ->
            Evergreen.V65.AtChat.RichText.EscapedBackslash

        Evergreen.V64.AtChat.RichText.EscapedBacktick ->
            Evergreen.V65.AtChat.RichText.EscapedBacktick

        Evergreen.V64.AtChat.RichText.EscapedAtSymbol ->
            Evergreen.V65.AtChat.RichText.EscapedAtSymbol

        Evergreen.V64.AtChat.RichText.EscapedBold ->
            Evergreen.V65.AtChat.RichText.EscapedBold

        Evergreen.V64.AtChat.RichText.EscapedItalic ->
            Evergreen.V65.AtChat.RichText.EscapedItalic

        Evergreen.V64.AtChat.RichText.EscapedStrikethrough ->
            Evergreen.V65.AtChat.RichText.EscapedStrikethrough

        Evergreen.V64.AtChat.RichText.EscapedSpoilered ->
            Evergreen.V65.AtChat.RichText.EscapedSpoilered


migrate_AtChat_RichText_HasLeadingLineBreak :
    Evergreen.V64.AtChat.RichText.HasLeadingLineBreak
    -> Evergreen.V65.AtChat.RichText.HasLeadingLineBreak
migrate_AtChat_RichText_HasLeadingLineBreak old =
    case old of
        Evergreen.V64.AtChat.RichText.HasLeadingLineBreak ->
            Evergreen.V65.AtChat.RichText.HasLeadingLineBreak

        Evergreen.V64.AtChat.RichText.NoLeadingLineBreak ->
            Evergreen.V65.AtChat.RichText.NoLeadingLineBreak


migrate_AtChat_RichText_HeadingLevel :
    Evergreen.V64.AtChat.RichText.HeadingLevel
    -> Evergreen.V65.AtChat.RichText.HeadingLevel
migrate_AtChat_RichText_HeadingLevel old =
    case old of
        Evergreen.V64.AtChat.RichText.H1 ->
            Evergreen.V65.AtChat.RichText.H1

        Evergreen.V64.AtChat.RichText.H2 ->
            Evergreen.V65.AtChat.RichText.H2

        Evergreen.V64.AtChat.RichText.H3 ->
            Evergreen.V65.AtChat.RichText.H3

        Evergreen.V64.AtChat.RichText.Small ->
            Evergreen.V65.AtChat.RichText.Small


migrate_AtChat_RichText_Language : Evergreen.V64.AtChat.RichText.Language -> Evergreen.V65.AtChat.RichText.Language
migrate_AtChat_RichText_Language old =
    case old of
        Evergreen.V64.AtChat.RichText.Language w3_x0 ->
            Evergreen.V65.AtChat.RichText.Language w3_x0

        Evergreen.V64.AtChat.RichText.NoLanguage ->
            Evergreen.V65.AtChat.RichText.NoLanguage


migrate_AtChat_UploadState : Evergreen.V64.AtChat.UploadState -> Evergreen.V65.AtChat.UploadState
migrate_AtChat_UploadState old =
    case old of
        Evergreen.V64.AtChat.Encrypting ->
            Evergreen.V65.AtChat.Encrypting

        Evergreen.V64.AtChat.Uploading ->
            Evergreen.V65.AtChat.Uploading

        Evergreen.V64.AtChat.Uploaded w3_x0 ->
            Evergreen.V65.AtChat.Uploaded w3_x0

        Evergreen.V64.AtChat.UploadFailed w3_x0 ->
            Evergreen.V65.AtChat.UploadFailed w3_x0


migrate_AtChat_Call_RemoteCallData :
    Evergreen.V59.AtChat.Call.RemoteCallData
    -> Evergreen.V65.AtChat.Call.RemoteCallData
migrate_AtChat_Call_RemoteCallData old =
    { audioInputEnabled = old.audioInputEnabled
    , videoInputEnabled = old.videoInputEnabled
    , screenShareEnabled = old.screenShareEnabled
    }


migrate_AtChat_DmChannel_DiscordFrontendDmChannel :
    Evergreen.V64.AtChat.DmChannel.DiscordFrontendDmChannel
    -> Evergreen.V65.AtChat.DmChannel.DiscordFrontendDmChannel
migrate_AtChat_DmChannel_DiscordFrontendDmChannel old =
    { messages = migrate_AtChat_MessageArray_MessageArray identity identity old.messages
    , visibleMessages = migrate_AtChat_VisibleMessages_VisibleMessages old.visibleMessages
    , lastTypedAt =
        SeqDict.map
            (\_ -> \w3_r2 -> { time = w3_r2.time, messageIndex = Maybe.map migrate_AtChat_Id_Id w3_r2.messageIndex })
            old.lastTypedAt
    , members = old.members
    , dateDividerDrawings = SeqDict.map (\_ -> migrate_AtChat_Drawing_Drawing identity) old.dateDividerDrawings
    }


migrate_AtChat_DmChannel_FrontendDmChannel :
    Evergreen.V64.AtChat.DmChannel.FrontendDmChannel
    -> Evergreen.V65.AtChat.DmChannel.FrontendDmChannel
migrate_AtChat_DmChannel_FrontendDmChannel old =
    { messages = migrate_AtChat_MessageArray_MessageArray migrate_AtChat_Id_Id migrate_AtChat_Id_Id old.messages
    , visibleMessages = migrate_AtChat_VisibleMessages_VisibleMessages old.visibleMessages
    , lastTypedAt =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k
                    , (\w3_r2 ->
                        { threadRoute = migrate_AtChat_Id_ThreadRouteWithMaybeMessage w3_r2.threadRoute
                        , time = w3_r2.time
                        }
                      )
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.lastTypedAt)
            )
    , threads =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_Thread_FrontendThread w3_p1_v )
                )
                (SeqDict.toList old.threads)
            )
    , games =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_Game_MatchData w3_p1_v ))
                (SeqDict.toList old.games)
            )
    , dateDividerDrawings =
        SeqDict.map
            (\_ -> migrate_AtChat_Drawing_Drawing migrate_AtChat_Id_Id)
            old.dateDividerDrawings
    , e2ee = migrate_AtChat_DmChannel_E2eeStatus old.e2ee
    }


migrate_AtChat_LocalState_AdminStatus :
    Evergreen.V64.AtChat.LocalState.AdminStatus
    -> Evergreen.V65.AtChat.LocalState.AdminStatus
migrate_AtChat_LocalState_AdminStatus old =
    case old of
        Evergreen.V64.AtChat.LocalState.IsAdmin w3_x0 ->
            Evergreen.V65.AtChat.LocalState.IsAdmin (migrate_AtChat_LocalState_AdminData w3_x0)

        Evergreen.V64.AtChat.LocalState.IsAdminButDataNotLoaded ->
            Evergreen.V65.AtChat.LocalState.IsAdminButDataNotLoaded

        Evergreen.V64.AtChat.LocalState.IsNotAdmin ->
            Evergreen.V65.AtChat.LocalState.IsNotAdmin


migrate_AtChat_LocalState_DiscordFrontendGuild :
    Evergreen.V64.AtChat.LocalState.DiscordFrontendGuild
    -> Evergreen.V65.AtChat.LocalState.DiscordFrontendGuild
migrate_AtChat_LocalState_DiscordFrontendGuild old =
    { name = old.name
    , icon = old.icon
    , channels = SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordFrontendChannel) old.channels
    , categories = SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordCategory) old.categories
    , membersAndOwner = old.membersAndOwner
    , stickers = SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList old.stickers))
    , customEmojis = SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList old.customEmojis))
    , roles = SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordRole) old.roles
    , lastTypedAt = SeqDict.map (\_ -> migrate_AtChat_Thread_LastTypedAt identity) old.lastTypedAt
    }


migrate_AtChat_LocalState_FrontendGuild :
    Evergreen.V64.AtChat.LocalState.FrontendGuild
    -> Evergreen.V65.AtChat.LocalState.FrontendGuild
migrate_AtChat_LocalState_FrontendGuild old =
    { createdAt = old.createdAt
    , createdBy = migrate_AtChat_Id_Id old.createdBy
    , name = old.name
    , icon = old.icon
    , channels =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_LocalState_FrontendChannel w3_p1_v )
                )
                (SeqDict.toList old.channels)
            )
    , membersAndOwner =
        migrate_AtChat_MembersAndOwner_MembersAndOwner
            migrate_AtChat_Id_Id
            migrate_AtChat_LocalState_GuildMember
            old.membersAndOwner
    , invites =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_SecretId_SecretId w3_p1_k
                    , (\w3_r2 -> { createdAt = w3_r2.createdAt, createdBy = migrate_AtChat_Id_Id w3_r2.createdBy })
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.invites)
            )
    , lastTypedAt =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_Thread_LastTypedAt migrate_AtChat_Id_Id w3_p1_v )
                )
                (SeqDict.toList old.lastTypedAt)
            )
    }


migrate_AtChat_LocalState_JoinGuildError :
    Evergreen.V64.AtChat.LocalState.JoinGuildError
    -> Evergreen.V65.AtChat.LocalState.JoinGuildError
migrate_AtChat_LocalState_JoinGuildError old =
    case old of
        Evergreen.V64.AtChat.LocalState.AlreadyJoined ->
            Evergreen.V65.AtChat.LocalState.AlreadyJoined

        Evergreen.V64.AtChat.LocalState.InviteIsInvalid ->
            Evergreen.V65.AtChat.LocalState.InviteIsInvalid

        Evergreen.V64.AtChat.LocalState.YouAreBanned ->
            Evergreen.V65.AtChat.LocalState.YouAreBanned


migrate_AtChat_LocalState_SlackFrontendDmChannel :
    Evergreen.V64.AtChat.LocalState.SlackFrontendDmChannel
    -> Evergreen.V65.AtChat.LocalState.SlackFrontendDmChannel
migrate_AtChat_LocalState_SlackFrontendDmChannel old =
    { teamId = old.teamId
    , members = old.members
    , messages = migrate_AtChat_MessageArray_MessageArray identity identity old.messages
    , visibleMessages = migrate_AtChat_VisibleMessages_VisibleMessages old.visibleMessages
    , threads =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_Thread_SlackFrontendThread w3_p1_v )
                )
                (SeqDict.toList old.threads)
            )
    }


migrate_AtChat_LocalState_SlackFrontendWorkspace :
    Evergreen.V64.AtChat.LocalState.SlackFrontendWorkspace
    -> Evergreen.V65.AtChat.LocalState.SlackFrontendWorkspace
migrate_AtChat_LocalState_SlackFrontendWorkspace old =
    { name = old.name
    , icon = old.icon
    , channels = SeqDict.map (\_ -> migrate_AtChat_LocalState_SlackFrontendChannel) old.channels
    , customEmojis = SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList old.customEmojis))
    }


migrate_AtChat_TextEditor_LocalState :
    Evergreen.V59.AtChat.TextEditor.LocalState
    -> Evergreen.V65.AtChat.TextEditor.LocalState
migrate_AtChat_TextEditor_LocalState old =
    { undoPoint =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                (SeqDict.toList old.undoPoint)
            )
    , history =
        Array.map
            (\( w3_t2_0, w3_t2_1 ) -> ( migrate_AtChat_Id_Id w3_t2_0, migrate_AtChat_TextEditor_EditChange w3_t2_1 ))
            old.history
    , cursorPosition =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                (SeqDict.toList old.cursorPosition)
            )
    }


migrate_AtChat_User_LocalUser : Evergreen.V64.AtChat.User.LocalUser -> Evergreen.V65.AtChat.User.LocalUser
migrate_AtChat_User_LocalUser old =
    { session = migrate_AtChat_UserSession_UserSession old.session
    , currentlyViewing = migrate_AtChat_UserSession_Viewing old.currentlyViewing
    , user = migrate_AtChat_User_FrontendCurrentUser old.user
    , otherUsers =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_User_FrontendUser w3_p1_v ))
                (SeqDict.toList old.otherUsers)
            )
    , discordUsers = migrate_AtChat_LinkedAndOtherDiscordUsers_LinkedAndOtherDiscordUsers old.discordUsers
    , slackUsers = SeqDict.map (\_ -> migrate_AtChat_UserSession_SlackFrontendUser) old.slackUsers
    , linkedSlackUsers = old.linkedSlackUsers
    , slackUsersNeedingAuth = old.slackUsersNeedingAuth
    , timezone = old.timezone
    , userAgent = old.userAgent
    , stickers =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                (SeqDict.toList old.stickers)
            )
    , customEmojis =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                (SeqDict.toList old.customEmojis)
            )
    }


migrate_AtChat_UserSession_FrontendUserSession :
    Evergreen.V64.AtChat.UserSession.FrontendUserSession
    -> Evergreen.V65.AtChat.UserSession.FrontendUserSession
migrate_AtChat_UserSession_FrontendUserSession old =
    { notificationMode = migrate_AtChat_UserSession_NotificationMode old.notificationMode
    , currentlyViewing = SeqDict.map (\_ -> migrate_AtChat_UserSession_Viewing) old.currentlyViewing
    , userAgent = old.userAgent
    , lastActiveAt = old.lastActiveAt
    }


migrate_AtChat_Protocol_LocalChange :
    Evergreen.V64.AtChat.Protocol.LocalChange
    -> Evergreen.V65.AtChat.Protocol.LocalChange
migrate_AtChat_Protocol_LocalChange old =
    case old of
        Evergreen.V64.AtChat.Protocol.Local_Invalid ->
            Evergreen.V65.AtChat.Protocol.Local_Invalid

        Evergreen.V64.AtChat.Protocol.Local_Admin w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_Admin (migrate_AtChat_Pages_Admin_AdminChange w3_x0)

        Evergreen.V64.AtChat.Protocol.Local_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V65.AtChat.Protocol.Local_SendMessage
                w3_x0
                w3_x1
                (migrate_AtChat_Id_GuildOrDmId w3_x2)
                w3_x3
                (migrate_AtChat_Message_ThreadRouteWithRepliedTo w3_x4)
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x5)
                    )
                )
                (List.map migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x6)

        Evergreen.V64.AtChat.Protocol.Local_Discord_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V65.AtChat.Protocol.Local_Discord_SendMessage
                w3_x0
                w3_x1
                (migrate_AtChat_Id_DiscordGuildOrDmId w3_x2)
                w3_x3
                (migrate_AtChat_Id_ThreadRouteWithMaybeMessage w3_x4)
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x5)
                    )
                )

        Evergreen.V64.AtChat.Protocol.Local_Slack_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V65.AtChat.Protocol.Local_Slack_SendMessage
                w3_x0
                w3_x1
                (migrate_AtChat_Id_SlackGuildOrDmId w3_x2)
                (migrate_AtChat_Id_ThreadRoute w3_x3)
                w3_x4
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x5)
                    )
                )

        Evergreen.V64.AtChat.Protocol.Local_Slack_SendEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V65.AtChat.Protocol.Local_Slack_SendEditMessage
                w3_x0
                w3_x1
                (migrate_AtChat_Id_SlackGuildOrDmId w3_x2)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x3)
                w3_x4

        Evergreen.V64.AtChat.Protocol.Local_Slack_UnlinkUser w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_Slack_UnlinkUser w3_x0

        Evergreen.V64.AtChat.Protocol.Local_Slack_ReloadUser w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_Slack_ReloadUser w3_x0

        Evergreen.V64.AtChat.Protocol.Local_NewChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Local_NewChannel w3_x0 (migrate_AtChat_Id_Id w3_x1) w3_x2 w3_x3

        Evergreen.V64.AtChat.Protocol.Local_EditChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Local_EditChannel
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                w3_x2
                w3_x3

        Evergreen.V64.AtChat.Protocol.Local_DeleteChannel w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_DeleteChannel (migrate_AtChat_Id_Id w3_x0) (migrate_AtChat_Id_Id w3_x1)

        Evergreen.V64.AtChat.Protocol.Local_EditGuildName w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_EditGuildName (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V64.AtChat.Protocol.Local_DeleteGuild w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_DeleteGuild (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V64.AtChat.Protocol.Local_LeaveGuild w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_LeaveGuild (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V64.AtChat.Protocol.Local_NewInviteLink w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_NewInviteLink
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_SecretId_SecretId w3_x2)

        Evergreen.V64.AtChat.Protocol.Local_DeleteInviteLink w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_DeleteInviteLink
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_SecretId_SecretId w3_x1)

        Evergreen.V64.AtChat.Protocol.Local_BanMember w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_BanMember (migrate_AtChat_Id_Id w3_x0) (migrate_AtChat_Id_Id w3_x1)

        Evergreen.V64.AtChat.Protocol.Local_NewGuild w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_NewGuild
                w3_x0
                w3_x1
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_Id_Id w3_x2)

        Evergreen.V64.AtChat.Protocol.Local_MemberTyping w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_MemberTyping
                w3_x0
                ((\( w3_t1_0, w3_t1_1 ) ->
                    ( migrate_AtChat_Id_AnyGuildOrDmId w3_t1_0, migrate_AtChat_Id_ThreadRoute w3_t1_1 )
                 )
                    w3_x1
                )

        Evergreen.V64.AtChat.Protocol.Local_AddReactionEmoji w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_AddReactionEmoji
                (migrate_AtChat_Id_AnyGuildOrDmId w3_x0)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x1)
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x2)

        Evergreen.V64.AtChat.Protocol.Local_RemoveReactionEmoji w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_RemoveReactionEmoji
                (migrate_AtChat_Id_AnyGuildOrDmId w3_x0)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x1)
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x2)

        Evergreen.V64.AtChat.Protocol.Local_SendEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V65.AtChat.Protocol.Local_SendEditMessage
                w3_x0
                w3_x1
                (migrate_AtChat_Id_GuildOrDmId w3_x2)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x3)
                w3_x4
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x5)
                    )
                )

        Evergreen.V64.AtChat.Protocol.Local_Discord_SendEditGuildMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V65.AtChat.Protocol.Local_Discord_SendEditGuildMessage
                w3_x0
                w3_x1
                w3_x2
                w3_x3
                w3_x4
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x5)
                w3_x6

        Evergreen.V64.AtChat.Protocol.Local_Discord_SendEditDmMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V65.AtChat.Protocol.Local_Discord_SendEditDmMessage
                w3_x0
                w3_x1
                (migrate_AtChat_Id_Viewing_DiscordDmId w3_x2)
                (migrate_AtChat_Id_Id w3_x3)
                w3_x4

        Evergreen.V64.AtChat.Protocol.Local_MemberEditTyping w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_MemberEditTyping
                w3_x0
                (migrate_AtChat_Id_AnyGuildOrDmId w3_x1)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x2)

        Evergreen.V64.AtChat.Protocol.Local_SetLastViewed w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_SetLastViewed
                (migrate_AtChat_Id_AnyGuildOrDmId w3_x0)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x1)

        Evergreen.V64.AtChat.Protocol.Local_DeleteMessage w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_DeleteMessage
                (migrate_AtChat_Id_AnyGuildOrDmId w3_x0)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x1)

        Evergreen.V64.AtChat.Protocol.Local_CurrentlyViewing w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_CurrentlyViewing w3_x0 (migrate_AtChat_SetViewing_SetViewing w3_x1)

        Evergreen.V64.AtChat.Protocol.Local_SetName w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_SetName w3_x0

        Evergreen.V64.AtChat.Protocol.Local_LoadChannelMessages w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_LoadChannelMessages
                (migrate_AtChat_Id_GuildOrDmId w3_x0)
                (migrate_AtChat_VisibleMessages_PageRequest w3_x1)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_DmChannel_LoadedMessages w3_x2)

        Evergreen.V64.AtChat.Protocol.Local_LoadThreadMessages w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Local_LoadThreadMessages
                (migrate_AtChat_Id_GuildOrDmId w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_VisibleMessages_PageRequest w3_x2)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message migrate_AtChat_Id_Id migrate_AtChat_Id_Id w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x3
                )

        Evergreen.V64.AtChat.Protocol.Local_Slack_LoadChannelMessages w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_Slack_LoadChannelMessages
                (migrate_AtChat_Id_SlackGuildOrDmId w3_x0)
                (migrate_AtChat_VisibleMessages_PageRequest w3_x1)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message identity identity w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x2
                )

        Evergreen.V64.AtChat.Protocol.Local_Slack_LoadThreadMessages w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Local_Slack_LoadThreadMessages
                (migrate_AtChat_Id_SlackGuildOrDmId w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_VisibleMessages_PageRequest w3_x2)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message identity identity w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x3
                )

        Evergreen.V64.AtChat.Protocol.Local_Discord_LoadChannelMessages w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_Discord_LoadChannelMessages
                (migrate_AtChat_Id_DiscordGuildOrDmId w3_x0)
                (migrate_AtChat_VisibleMessages_PageRequest w3_x1)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message identity identity w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x2
                )

        Evergreen.V64.AtChat.Protocol.Local_Discord_LoadThreadMessages w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Local_Discord_LoadThreadMessages
                (migrate_AtChat_Id_DiscordGuildOrDmId w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_VisibleMessages_PageRequest w3_x2)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message identity identity w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x3
                )

        Evergreen.V64.AtChat.Protocol.Local_SetGuildNotificationLevel w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_SetGuildNotificationLevel
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_User_NotificationLevel w3_x1)

        Evergreen.V64.AtChat.Protocol.Local_SetDiscordGuildNotificationLevel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_SetDiscordGuildNotificationLevel
                w3_x0
                w3_x1
                (migrate_AtChat_User_NotificationLevel w3_x2)

        Evergreen.V64.AtChat.Protocol.Local_SetSlackWorkspaceNotificationLevel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_SetSlackWorkspaceNotificationLevel
                w3_x0
                w3_x1
                (migrate_AtChat_User_NotificationLevel w3_x2)

        Evergreen.V64.AtChat.Protocol.Local_SetNotificationMode w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_SetNotificationMode (migrate_AtChat_UserSession_NotificationMode w3_x0)

        Evergreen.V64.AtChat.Protocol.Local_ExpandUserOptionSection w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_ExpandUserOptionSection
                (migrate_AtChat_UserSession_UserOptionSection w3_x0)
                w3_x1

        Evergreen.V64.AtChat.Protocol.Local_CollapseUserOptionSection w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_CollapseUserOptionSection
                (migrate_AtChat_UserSession_UserOptionSection w3_x0)

        Evergreen.V64.AtChat.Protocol.Local_SetSheepGameQuestions w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_SetSheepGameQuestions
                (migrate_AtChat_IdArray_IdArray migrate_AtChat_UserSession_SheepGameQuestion w3_x0)

        Evergreen.V64.AtChat.Protocol.Local_SetEmailNotifications w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_SetEmailNotifications (migrate_AtChat_User_EmailNotifications w3_x0)

        Evergreen.V64.AtChat.Protocol.Local_SetEmbedVisibility w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_SetEmbedVisibility (migrate_AtChat_User_EmbedVisibility w3_x0)

        Evergreen.V64.AtChat.Protocol.Local_SetDeletedMessageVisibility w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_SetDeletedMessageVisibility
                (migrate_AtChat_User_DeletedMessageVisibility w3_x0)

        Evergreen.V64.AtChat.Protocol.Local_ScheduleAccountDeletion w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_ScheduleAccountDeletion w3_x0

        Evergreen.V64.AtChat.Protocol.Local_CancelAccountDeletion ->
            Evergreen.V65.AtChat.Protocol.Local_CancelAccountDeletion

        Evergreen.V64.AtChat.Protocol.Local_RegisterPushSubscription w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_RegisterPushSubscription w3_x0 w3_x1

        Evergreen.V64.AtChat.Protocol.Local_TextEditor w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_TextEditor (migrate_AtChat_TextEditor_LocalChange w3_x0)

        Evergreen.V64.AtChat.Protocol.Local_UnlinkDiscordUser w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_UnlinkDiscordUser w3_x0

        Evergreen.V64.AtChat.Protocol.Local_StartReloadingDiscordUser w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_StartReloadingDiscordUser w3_x0 w3_x1

        Evergreen.V64.AtChat.Protocol.Local_LinkDiscordAcknowledgementIsChecked w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_LinkDiscordAcknowledgementIsChecked w3_x0

        Evergreen.V64.AtChat.Protocol.Local_LinkSlackAcknowledgementIsChecked w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_LinkSlackAcknowledgementIsChecked w3_x0

        Evergreen.V64.AtChat.Protocol.Local_SetDomainWhitelist w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_SetDomainWhitelist w3_x0 (migrate_AtChat_RichText_Domain w3_x1)

        Evergreen.V64.AtChat.Protocol.Local_SetEmojiSkinTone w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_SetEmojiSkinTone (Maybe.map migrate_AtChat_Emoji_SkinTone w3_x0)

        Evergreen.V64.AtChat.Protocol.Local_SetUserColor w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_SetUserColor w3_x0

        Evergreen.V64.AtChat.Protocol.Local_AddCustomEmojisAndStickersToUser w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_AddCustomEmojisAndStickersToUser
                (SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList w3_x0)))
                (SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList w3_x1)))

        Evergreen.V64.AtChat.Protocol.Local_VoiceChatChange w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_VoiceChatChange (migrate_AtChat_Call_LocalChange w3_x0)

        Evergreen.V64.AtChat.Protocol.Local_Game w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_Game
                (migrate_AtChat_Id_GuildOrDmId w3_x0)
                (migrate_AtChat_Game_LocalChange w3_x1)

        Evergreen.V64.AtChat.Protocol.Local_Drawing w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_Drawing
                (migrate_AtChat_Id_AnyGuildOrDmId w3_x0)
                (migrate_AtChat_Drawing_AnchorType w3_x1)
                (migrate_AtChat_Drawing_LocalChange w3_x2)

        Evergreen.V64.AtChat.Protocol.Local_SetMuteChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_SetMuteChannel
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_MuteSettings_IsMuted w3_x2)

        Evergreen.V64.AtChat.Protocol.Local_SetMuteThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Local_SetMuteThread
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Id_Id w3_x2)
                (migrate_AtChat_MuteSettings_IsMuted w3_x3)

        Evergreen.V64.AtChat.Protocol.Local_SetMuteDiscordChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Local_SetMuteDiscordChannel
                w3_x0
                w3_x1
                w3_x2
                (migrate_AtChat_MuteSettings_IsMuted w3_x3)

        Evergreen.V64.AtChat.Protocol.Local_SetMuteDiscordThread w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V65.AtChat.Protocol.Local_SetMuteDiscordThread
                w3_x0
                w3_x1
                w3_x2
                (migrate_AtChat_Id_Id w3_x3)
                (migrate_AtChat_MuteSettings_IsMuted w3_x4)

        Evergreen.V64.AtChat.Protocol.Local_SetMuteGuild w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_SetMuteGuild
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_MuteSettings_IsMuted w3_x1)

        Evergreen.V64.AtChat.Protocol.Local_SetMuteDiscordGuild w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_SetMuteDiscordGuild
                w3_x0
                w3_x1
                (migrate_AtChat_MuteSettings_IsMuted w3_x2)

        Evergreen.V64.AtChat.Protocol.Local_SetMuteSlackWorkspace w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_SetMuteSlackWorkspace
                w3_x0
                w3_x1
                (migrate_AtChat_MuteSettings_IsMuted w3_x2)

        Evergreen.V64.AtChat.Protocol.Local_SetMuteSlackChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Local_SetMuteSlackChannel
                w3_x0
                w3_x1
                w3_x2
                (migrate_AtChat_MuteSettings_IsMuted w3_x3)

        Evergreen.V64.AtChat.Protocol.Local_SetMuteSlackThread w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V65.AtChat.Protocol.Local_SetMuteSlackThread
                w3_x0
                w3_x1
                w3_x2
                (migrate_AtChat_Id_Id w3_x3)
                (migrate_AtChat_MuteSettings_IsMuted w3_x4)

        Evergreen.V64.AtChat.Protocol.Local_SetMuteDiscordDm w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_SetMuteDiscordDm w3_x0 w3_x1 (migrate_AtChat_MuteSettings_IsMuted w3_x2)

        Evergreen.V64.AtChat.Protocol.Local_SetMuteSlackDm w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_SetMuteSlackDm w3_x0 w3_x1 (migrate_AtChat_MuteSettings_IsMuted w3_x2)

        Evergreen.V64.AtChat.Protocol.Local_SetMuteSlackDmThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Local_SetMuteSlackDmThread
                w3_x0
                w3_x1
                (migrate_AtChat_Id_Id w3_x2)
                (migrate_AtChat_MuteSettings_IsMuted w3_x3)

        Evergreen.V64.AtChat.Protocol.Local_RequestE2ee w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_RequestE2ee (migrate_AtChat_Id_Viewing_DmId w3_x0)

        Evergreen.V64.AtChat.Protocol.Local_DeclineE2eeRequestAsInitiator w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_DeclineE2eeRequestAsInitiator (migrate_AtChat_Id_Viewing_DmId w3_x0)

        Evergreen.V64.AtChat.Protocol.Local_DeclineE2eeRequest w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_DeclineE2eeRequest (migrate_AtChat_Id_Viewing_DmId w3_x0)

        Evergreen.V64.AtChat.Protocol.Local_SetPublicKey w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_SetPublicKey
                w3_x0
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Viewing_DmId w3_p2_k
                                    , migrate_AtChat_Protocol_ChannelDataToEncrypt w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x1
                )

        Evergreen.V64.AtChat.Protocol.Local_EncryptOldMessages w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_EncryptOldMessages
                (migrate_AtChat_Id_Viewing_DmId w3_x0)
                (List.map
                    (\( w3_t2_0, w3_t2_1, w3_t2_2 ) ->
                        ( migrate_AtChat_Id_ThreadRouteWithMessage w3_t2_0
                        , w3_t2_1
                        , migrate_AtChat_Encryption_EncryptedData w3_t2_2
                        )
                    )
                    w3_x1
                )

        Evergreen.V64.AtChat.Protocol.Local_DisableE2ee w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Local_DisableE2ee
                (migrate_AtChat_Id_Viewing_DmId w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_Protocol_ChannelDataToDecrypt w3_x1)

        Evergreen.V64.AtChat.Protocol.Local_DecryptOldMessages w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_DecryptOldMessages
                (migrate_AtChat_Id_Viewing_DmId w3_x0)
                w3_x1
                (List.map
                    (\( w3_t2_0, w3_t2_1 ) ->
                        ( migrate_AtChat_Id_ThreadRouteWithMessage w3_t2_0
                        , migrate_AtChat_Message_MessageContent migrate_AtChat_Id_Id migrate_AtChat_Id_Id w3_t2_1
                        )
                    )
                    w3_x2
                )

        Evergreen.V64.AtChat.Protocol.Local_SetE2eeRisksAccepted w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_SetE2eeRisksAccepted w3_x0

        Evergreen.V64.AtChat.Protocol.Local_SetGuildOrder w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Local_SetGuildOrder (List.map migrate_AtChat_Id_AnyGuildId w3_x0)

        Evergreen.V64.AtChat.Protocol.Local_AcceptE2ee w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Local_AcceptE2ee
                (migrate_AtChat_Id_Viewing_DmId w3_x0)
                w3_x1
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Viewing_DmId w3_p2_k
                                    , migrate_AtChat_Protocol_ChannelDataToEncrypt w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x2
                )

        Evergreen.V64.AtChat.Protocol.Local_SendEncryptedMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V65.AtChat.Protocol.Local_SendEncryptedMessage
                w3_x0
                (migrate_AtChat_Id_Viewing_DmId w3_x1)
                w3_x2
                (migrate_AtChat_Encryption_EncryptedData w3_x3)
                w3_x4
                (migrate_AtChat_Message_ThreadRouteWithRepliedTo w3_x5)

        Evergreen.V64.AtChat.Protocol.Local_SendEncryptedEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V65.AtChat.Protocol.Local_SendEncryptedEditMessage
                w3_x0
                (migrate_AtChat_Id_Viewing_DmId w3_x1)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x2)
                w3_x3
                (migrate_AtChat_Encryption_EncryptedData w3_x4)


migrate_AtChat_Protocol_ServerChange :
    Evergreen.V64.AtChat.Protocol.ServerChange
    -> Evergreen.V65.AtChat.Protocol.ServerChange
migrate_AtChat_Protocol_ServerChange old =
    case old of
        Evergreen.V64.AtChat.Protocol.Server_SendMessage w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_SendMessage
                ((\w3_r1 ->
                    { senderId = migrate_AtChat_Id_Id w3_r1.senderId
                    , sender = migrate_AtChat_User_FrontendUser w3_r1.sender
                    , sentAt = w3_r1.sentAt
                    , guildOrDmId = migrate_AtChat_Id_GuildOrDmId w3_r1.guildOrDmId
                    , content =
                        migrate_Nonempty_Nonempty
                            (migrate_AtChat_RichText_RichText migrate_AtChat_Id_Id migrate_AtChat_Id_Id)
                            w3_r1.content
                    , threadRoute = migrate_AtChat_Message_ThreadRouteWithRepliedTo w3_r1.threadRoute
                    , attachedFiles =
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) -> ( migrate_AtChat_Id_Id w3_p2_k, w3_p2_v ))
                                (SeqDict.toList w3_r1.attachedFiles)
                            )
                    , stickers =
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) -> ( migrate_AtChat_Id_Id w3_p2_k, w3_p2_v ))
                                (SeqDict.toList w3_r1.stickers)
                            )
                    , repliedToData = migrate_AtChat_Protocol_RepliedToData w3_r1.repliedToData
                    }
                 )
                    w3_x0
                )

        Evergreen.V64.AtChat.Protocol.Server_Slack_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V65.AtChat.Protocol.Server_Slack_SendMessage
                w3_x0
                (migrate_AtChat_Id_SlackGuildOrDmId w3_x1)
                (migrate_AtChat_Id_ThreadRoute w3_x2)
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText identity identity) w3_x3)
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x4)
                    )
                )
                (Maybe.map (migrate_AtChat_Message_Message identity identity) w3_x5)

        Evergreen.V64.AtChat.Protocol.Server_Slack_EditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V65.AtChat.Protocol.Server_Slack_EditMessage
                w3_x0
                w3_x1
                (migrate_AtChat_Id_SlackGuildOrDmId w3_x2)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x3)
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText identity identity) w3_x4)

        Evergreen.V64.AtChat.Protocol.Server_Slack_DeleteMessage w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_Slack_DeleteMessage
                (migrate_AtChat_Id_SlackGuildOrDmId w3_x0)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_Slack_UnlinkUser w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_Slack_UnlinkUser w3_x0

        Evergreen.V64.AtChat.Protocol.Server_Slack_UserLoaded w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_Slack_UserLoaded
                w3_x0
                (migrate_AtChat_UserSession_SlackFrontendUser w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_Slack_WorkspaceRenamed w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_Slack_WorkspaceRenamed w3_x0 w3_x1

        Evergreen.V64.AtChat.Protocol.Server_Slack_ChannelRenamed w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_Slack_ChannelRenamed w3_x0 w3_x1 w3_x2

        Evergreen.V64.AtChat.Protocol.Server_Slack_NeedsAuthAgain w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_Slack_NeedsAuthAgain w3_x0

        Evergreen.V64.AtChat.Protocol.Server_Slack_GotMessageEmbed w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_Slack_GotMessageEmbed
                (migrate_AtChat_Id_SlackGuildOrDmId w3_x0)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x1)
                w3_x2

        Evergreen.V64.AtChat.Protocol.Server_Slack_LinkedUserLoaded w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_Slack_LinkedUserLoaded
                w3_x0
                w3_x1
                ((\w3_r1 ->
                    { workspaces = SeqDict.map (\_ -> migrate_AtChat_LocalState_SlackFrontendWorkspace) w3_r1.workspaces
                    , dmChannels = SeqDict.map (\_ -> migrate_AtChat_LocalState_SlackFrontendDmChannel) w3_r1.dmChannels
                    , users = SeqDict.map (\_ -> migrate_AtChat_UserSession_SlackFrontendUser) w3_r1.users
                    , customEmojis =
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) -> ( migrate_AtChat_Id_Id w3_p2_k, w3_p2_v ))
                                (SeqDict.toList w3_r1.customEmojis)
                            )
                    , markNewDmsAsViewed = w3_r1.markNewDmsAsViewed
                    }
                 )
                    w3_x2
                )

        Evergreen.V64.AtChat.Protocol.Server_Slack_CustomEmojisLoaded w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_Slack_CustomEmojisLoaded
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x0)
                    )
                )

        Evergreen.V64.AtChat.Protocol.Server_Slack_CustomEmojiAdded w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_Slack_CustomEmojiAdded w3_x0 (migrate_AtChat_Id_Id w3_x1) w3_x2

        Evergreen.V64.AtChat.Protocol.Server_Slack_AddReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_Slack_AddReactionEmoji
                w3_x0
                (migrate_AtChat_Id_SlackGuildOrDmId w3_x1)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x2)
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x3)

        Evergreen.V64.AtChat.Protocol.Server_Slack_RemoveReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_Slack_RemoveReactionEmoji
                w3_x0
                (migrate_AtChat_Id_SlackGuildOrDmId w3_x1)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x2)
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x3)

        Evergreen.V64.AtChat.Protocol.Server_Discord_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V65.AtChat.Protocol.Server_Discord_SendMessage
                w3_x0
                (migrate_AtChat_Id_DiscordGuildOrDmId w3_x1)
                (migrate_AtChat_UserSession_DiscordFrontendUser w3_x2)
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText identity identity) w3_x3)
                (migrate_AtChat_Id_ThreadRouteWithMaybeMessage w3_x4)
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x5)
                    )
                )
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x6)
                    )
                )

        Evergreen.V64.AtChat.Protocol.Server_NewChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_NewChannel w3_x0 (migrate_AtChat_Id_Id w3_x1) w3_x2 w3_x3

        Evergreen.V64.AtChat.Protocol.Server_ImportedChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_ImportedChannel
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_LocalState_FrontendChannel w3_x2)

        Evergreen.V64.AtChat.Protocol.Server_EditChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_EditChannel
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                w3_x2
                w3_x3

        Evergreen.V64.AtChat.Protocol.Server_DeleteChannel w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_DeleteChannel (migrate_AtChat_Id_Id w3_x0) (migrate_AtChat_Id_Id w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_EditGuildName w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_EditGuildName (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V64.AtChat.Protocol.Server_DeleteGuild w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_DeleteGuild (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V64.AtChat.Protocol.Server_NewInviteLink w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_NewInviteLink
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Id_Id w3_x2)
                (migrate_AtChat_SecretId_SecretId w3_x3)

        Evergreen.V64.AtChat.Protocol.Server_DeleteInviteLink w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_DeleteInviteLink
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_SecretId_SecretId w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_MemberJoined w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_MemberJoined
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Id_Id w3_x2)
                (migrate_AtChat_User_FrontendUser w3_x3)

        Evergreen.V64.AtChat.Protocol.Server_MemberLeft w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_MemberLeft (migrate_AtChat_Id_Id w3_x0) (migrate_AtChat_Id_Id w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_YouJoinedGuildByInvite w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_YouJoinedGuildByInvite
                (Result.mapError
                    migrate_AtChat_LocalState_JoinGuildError
                    (Result.map
                        (\w3_r2 ->
                            { guildId = migrate_AtChat_Id_Id w3_r2.guildId
                            , guild = migrate_AtChat_LocalState_FrontendGuild w3_r2.guild
                            , owner = migrate_AtChat_User_FrontendUser w3_r2.owner
                            , members =
                                SeqDict.fromList
                                    (List.map
                                        (\( w3_p3_k, w3_p3_v ) ->
                                            ( migrate_AtChat_Id_Id w3_p3_k, migrate_AtChat_User_FrontendUser w3_p3_v )
                                        )
                                        (SeqDict.toList w3_r2.members)
                                    )
                            }
                        )
                        w3_x0
                    )
                )

        Evergreen.V64.AtChat.Protocol.Server_MemberTyping w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_MemberTyping
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Id_GuildOrDmId w3_x2)
                (migrate_AtChat_Id_ThreadRoute w3_x3)

        Evergreen.V64.AtChat.Protocol.Server_DiscordGuildMemberTyping w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordGuildMemberTyping
                w3_x0
                w3_x1
                w3_x2
                w3_x3
                (migrate_AtChat_Id_ThreadRoute w3_x4)

        Evergreen.V64.AtChat.Protocol.Server_DiscordDmMemberTyping w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordDmMemberTyping w3_x0 w3_x1 w3_x2

        Evergreen.V64.AtChat.Protocol.Server_AddReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_AddReactionEmoji
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_GuildOrDmId w3_x1)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x2)
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x3)

        Evergreen.V64.AtChat.Protocol.Server_CallRecordingStarted w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_CallRecordingStarted
                (migrate_AtChat_Id_GuildOrDmId w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                w3_x2
                (migrate_NonemptySet_NonemptySet migrate_AtChat_Id_Id w3_x3)

        Evergreen.V64.AtChat.Protocol.Server_CallRecordingUploadProgress w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_CallRecordingUploadProgress
                (migrate_AtChat_Id_GuildOrDmId w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Message_CallRecordingFile migrate_AtChat_Id_Id w3_x2)

        Evergreen.V64.AtChat.Protocol.Server_CallRecordingUploadFinished w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_CallRecordingUploadFinished
                (migrate_AtChat_Id_GuildOrDmId w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Id_Id w3_x2)

        Evergreen.V64.AtChat.Protocol.Server_CallRecordingZipBuilt w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_CallRecordingZipBuilt
                (migrate_AtChat_Id_GuildOrDmId w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Message_CallRecordingZip w3_x2)

        Evergreen.V64.AtChat.Protocol.Server_RemoveReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_RemoveReactionEmoji
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_GuildOrDmId w3_x1)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x2)
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x3)

        Evergreen.V64.AtChat.Protocol.Server_DiscordAddReactionGuildEmoji w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordAddReactionGuildEmoji
                w3_x0
                w3_x1
                w3_x2
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x3)
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x4)

        Evergreen.V64.AtChat.Protocol.Server_DiscordAddReactionDmEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordAddReactionDmEmoji
                w3_x0
                w3_x1
                (migrate_AtChat_Id_Id w3_x2)
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x3)

        Evergreen.V64.AtChat.Protocol.Server_DiscordRemoveReactionGuildEmoji w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordRemoveReactionGuildEmoji
                w3_x0
                w3_x1
                w3_x2
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x3)
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x4)

        Evergreen.V64.AtChat.Protocol.Server_DiscordRemoveReactionDmEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordRemoveReactionDmEmoji
                w3_x0
                w3_x1
                (migrate_AtChat_Id_Id w3_x2)
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x3)

        Evergreen.V64.AtChat.Protocol.Server_SendEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V65.AtChat.Protocol.Server_SendEditMessage
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Id_GuildOrDmId w3_x2)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x3)
                (migrate_Nonempty_Nonempty
                    (migrate_AtChat_RichText_RichText migrate_AtChat_Id_Id migrate_AtChat_Id_Id)
                    w3_x4
                )
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x5)
                    )
                )

        Evergreen.V64.AtChat.Protocol.Server_DiscordSendEditGuildMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordSendEditGuildMessage
                w3_x0
                w3_x1
                w3_x2
                w3_x3
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x4)
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText identity identity) w3_x5)
                (migrate_AtChat_Message_ChangeAttachments w3_x6)

        Evergreen.V64.AtChat.Protocol.Server_DiscordSendEditDmMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordSendEditDmMessage
                w3_x0
                (migrate_AtChat_Id_Viewing_DiscordDmId w3_x1)
                (migrate_AtChat_Id_Id w3_x2)
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText identity identity) w3_x3)
                (migrate_AtChat_Message_ChangeAttachments w3_x4)

        Evergreen.V64.AtChat.Protocol.Server_MemberEditTyping w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_MemberEditTyping
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Id_AnyGuildOrDmId w3_x2)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x3)

        Evergreen.V64.AtChat.Protocol.Server_DeleteMessage w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_DeleteMessage
                (migrate_AtChat_Id_AnyGuildOrDmId w3_x0)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_DiscordDeleteGuildMessage w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordDeleteGuildMessage
                w3_x0
                w3_x1
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x2)

        Evergreen.V64.AtChat.Protocol.Server_DiscordForumPostDeleted w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordForumPostDeleted w3_x0 w3_x1 (migrate_AtChat_Id_Id w3_x2)

        Evergreen.V64.AtChat.Protocol.Server_DiscordDeleteDmMessage w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordDeleteDmMessage w3_x0 (migrate_AtChat_Id_Id w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_SetName w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_SetName (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V64.AtChat.Protocol.Server_SetUserColor w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_SetUserColor (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V64.AtChat.Protocol.Server_SetUserIcon w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_SetUserIcon (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V64.AtChat.Protocol.Server_SetGuildIcon w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_SetGuildIcon (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V64.AtChat.Protocol.Server_PushNotificationsReset w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_PushNotificationsReset w3_x0

        Evergreen.V64.AtChat.Protocol.Server_SetGuildNotificationLevel w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_SetGuildNotificationLevel
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_User_NotificationLevel w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_SetDiscordGuildNotificationLevel w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_SetDiscordGuildNotificationLevel
                w3_x0
                (migrate_AtChat_User_NotificationLevel w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_SetSlackWorkspaceNotificationLevel w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_SetSlackWorkspaceNotificationLevel
                w3_x0
                (migrate_AtChat_User_NotificationLevel w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_PushNotificationFailed w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_PushNotificationFailed w3_x0 w3_x1

        Evergreen.V64.AtChat.Protocol.Server_NewSession w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_NewSession w3_x0 (migrate_AtChat_UserSession_FrontendUserSession w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_LoggedOut w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_LoggedOut w3_x0

        Evergreen.V64.AtChat.Protocol.Server_CurrentlyViewing w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_CurrentlyViewing w3_x0 w3_x1 (migrate_AtChat_UserSession_Viewing w3_x2)

        Evergreen.V64.AtChat.Protocol.Server_ClientDisconnected w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_ClientDisconnected w3_x0 w3_x1 w3_x2

        Evergreen.V64.AtChat.Protocol.Server_TextEditor w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_TextEditor (migrate_AtChat_TextEditor_ServerChange w3_x0)

        Evergreen.V64.AtChat.Protocol.Server_LinkDiscordUser w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_LinkDiscordUser
                w3_x0
                (migrate_AtChat_LinkedAndOtherDiscordUsers_DiscordFrontendCurrentUser w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_UnlinkDiscordUser w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_UnlinkDiscordUser w3_x0

        Evergreen.V64.AtChat.Protocol.Server_DiscordChannelCreated w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 w3_x7 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordChannelCreated w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 w3_x7

        Evergreen.V64.AtChat.Protocol.Server_DiscordDmChannelCreated w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordDmChannelCreated w3_x0 w3_x1

        Evergreen.V64.AtChat.Protocol.Server_DiscordDmChannelRecipientRemoved w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordDmChannelRecipientRemoved w3_x0 w3_x1

        Evergreen.V64.AtChat.Protocol.Server_DiscordNeedsAuthAgain w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordNeedsAuthAgain w3_x0

        Evergreen.V64.AtChat.Protocol.Server_DiscordUserLoadingDataIsDone w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordUserLoadingDataIsDone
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

        Evergreen.V64.AtChat.Protocol.Server_StartReloadingDiscordUser w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_StartReloadingDiscordUser w3_x0 w3_x1

        Evergreen.V64.AtChat.Protocol.Server_LoadingDiscordChannelChanged w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_LoadingDiscordChannelChanged
                w3_x0
                (Maybe.map (migrate_AtChat_LocalState_LoadingDiscordChannel identity) w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_LoadAdminData w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_LoadAdminData (migrate_AtChat_Pages_Admin_InitAdminData w3_x0)

        Evergreen.V64.AtChat.Protocol.Server_NewLog w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_NewLog w3_x0 (migrate_AtChat_Log_Log w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_BackupGenerated w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_BackupGenerated (migrate_AtChat_LocalState_LastBackup w3_x0)

        Evergreen.V64.AtChat.Protocol.Server_GotGuildMessageEmbed w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_GotGuildMessageEmbed
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x2)
                w3_x3

        Evergreen.V64.AtChat.Protocol.Server_GotDmMessageEmbed w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_GotDmMessageEmbed
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x1)
                w3_x2

        Evergreen.V64.AtChat.Protocol.Server_GotDiscordGuildMessageEmbed w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_GotDiscordGuildMessageEmbed
                w3_x0
                w3_x1
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x2)
                w3_x3

        Evergreen.V64.AtChat.Protocol.Server_GotDiscordDmMessageEmbed w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_GotDiscordDmMessageEmbed w3_x0 (migrate_AtChat_Id_Id w3_x1) w3_x2

        Evergreen.V64.AtChat.Protocol.Server_DiscordGuildJoinedOrCreated w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordGuildJoinedOrCreated
                w3_x0
                w3_x1
                (migrate_AtChat_LocalState_DiscordFrontendGuild w3_x2)

        Evergreen.V64.AtChat.Protocol.Server_DiscordGuildLeftOrDeleted w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordGuildLeftOrDeleted w3_x0 w3_x1

        Evergreen.V64.AtChat.Protocol.Server_DiscordUpdateChannel w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordUpdateChannel w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6

        Evergreen.V64.AtChat.Protocol.Server_DiscordChannelDeleted w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordChannelDeleted w3_x0 w3_x1

        Evergreen.V64.AtChat.Protocol.Server_DiscordUpdateCategory w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordUpdateCategory
                w3_x0
                w3_x1
                (migrate_AtChat_LocalState_DiscordCategory w3_x2)

        Evergreen.V64.AtChat.Protocol.Server_DiscordCategoryDeleted w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordCategoryDeleted w3_x0 w3_x1

        Evergreen.V64.AtChat.Protocol.Server_DiscordUpdateGuild w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordUpdateGuild
                w3_x0
                w3_x1
                w3_x2
                (SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordRole) w3_x3)

        Evergreen.V64.AtChat.Protocol.Server_DiscordUpdateRole w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordUpdateRole
                w3_x0
                w3_x1
                (migrate_AtChat_LocalState_DiscordRole w3_x2)

        Evergreen.V64.AtChat.Protocol.Server_DiscordUpdateGuildCustomEmojis w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordUpdateGuildCustomEmojis
                w3_x0
                (SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList w3_x1)))

        Evergreen.V64.AtChat.Protocol.Server_UpdateDiscordMembers w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_UpdateDiscordMembers w3_x0 w3_x1

        Evergreen.V64.AtChat.Protocol.Server_DiscordGuildMemberJoined w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordGuildMemberJoined w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5

        Evergreen.V64.AtChat.Protocol.Server_LinkedDiscordUserStickersLoaded w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_LinkedDiscordUserStickersLoaded
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x0)
                    )
                )

        Evergreen.V64.AtChat.Protocol.Server_LinkedDiscordUserCustomEmojisLoaded w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_LinkedDiscordUserCustomEmojisLoaded
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x0)
                    )
                )

        Evergreen.V64.AtChat.Protocol.Server_VoiceChatChange w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_VoiceChatChange (migrate_AtChat_Call_ServerChange w3_x0)

        Evergreen.V64.AtChat.Protocol.Server_Game w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_Game
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_GuildOrDmId w3_x1)
                (migrate_AtChat_Game_LocalChange w3_x2)

        Evergreen.V64.AtChat.Protocol.Server_Drawing w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_Drawing
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_AnyGuildOrDmId w3_x1)
                (migrate_AtChat_Drawing_AnchorType w3_x2)
                (migrate_AtChat_Drawing_LocalChange w3_x3)

        Evergreen.V64.AtChat.Protocol.Server_SetMuteChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_SetMuteChannel
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_MuteSettings_IsMuted w3_x2)

        Evergreen.V64.AtChat.Protocol.Server_SetMuteThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_SetMuteThread
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Id_Id w3_x2)
                (migrate_AtChat_MuteSettings_IsMuted w3_x3)

        Evergreen.V64.AtChat.Protocol.Server_SetMuteDiscordChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_SetMuteDiscordChannel
                w3_x0
                w3_x1
                (migrate_AtChat_MuteSettings_IsMuted w3_x2)

        Evergreen.V64.AtChat.Protocol.Server_SetMuteDiscordThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_SetMuteDiscordThread
                w3_x0
                w3_x1
                (migrate_AtChat_Id_Id w3_x2)
                (migrate_AtChat_MuteSettings_IsMuted w3_x3)

        Evergreen.V64.AtChat.Protocol.Server_SetMuteGuild w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_SetMuteGuild
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_MuteSettings_IsMuted w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_SetGuildOrder w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_SetGuildOrder (List.map migrate_AtChat_Id_AnyGuildId w3_x0)

        Evergreen.V64.AtChat.Protocol.Server_SetMuteDiscordGuild w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_SetMuteDiscordGuild w3_x0 (migrate_AtChat_MuteSettings_IsMuted w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_SetMuteSlackWorkspace w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_SetMuteSlackWorkspace w3_x0 (migrate_AtChat_MuteSettings_IsMuted w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_SetMuteSlackChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_SetMuteSlackChannel
                w3_x0
                w3_x1
                (migrate_AtChat_MuteSettings_IsMuted w3_x2)

        Evergreen.V64.AtChat.Protocol.Server_SetMuteSlackThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Protocol.Server_SetMuteSlackThread
                w3_x0
                w3_x1
                (migrate_AtChat_Id_Id w3_x2)
                (migrate_AtChat_MuteSettings_IsMuted w3_x3)

        Evergreen.V64.AtChat.Protocol.Server_SetMuteDiscordDm w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_SetMuteDiscordDm w3_x0 (migrate_AtChat_MuteSettings_IsMuted w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_SetMuteSlackDm w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_SetMuteSlackDm w3_x0 (migrate_AtChat_MuteSettings_IsMuted w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_SetMuteSlackDmThread w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_SetMuteSlackDmThread
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_MuteSettings_IsMuted w3_x2)

        Evergreen.V64.AtChat.Protocol.Server_DiscordAvatarsLoaded w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_DiscordAvatarsLoaded
                w3_x0
                (migrate_AtChat_UserSession_DiscordFrontendUser w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_E2eeRequested w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_E2eeRequested
                (migrate_AtChat_Id_Viewing_DmId w3_x0)
                ((\( w3_t1_0, w3_t1_1 ) -> ( migrate_AtChat_Id_Id w3_t1_0, w3_t1_1 )) w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_E2eeRequestCancelled w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_E2eeRequestCancelled (migrate_AtChat_Id_Viewing_DmId w3_x0)

        Evergreen.V64.AtChat.Protocol.Server_E2eeRequestDeclined w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_E2eeRequestDeclined
                (migrate_AtChat_Id_Viewing_DmId w3_x0)
                (migrate_AtChat_Id_Id w3_x1)

        Evergreen.V64.AtChat.Protocol.Server_E2eeAccepted w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_E2eeAccepted (migrate_AtChat_Id_Viewing_DmId w3_x0) w3_x1

        Evergreen.V64.AtChat.Protocol.Server_SetPublicKey w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Protocol.Server_SetPublicKey (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V64.AtChat.Protocol.Server_SendEncryptedMessage w3_x0 ->
            Evergreen.V65.AtChat.Protocol.Server_SendEncryptedMessage
                ((\w3_r1 ->
                    { senderId = migrate_AtChat_Id_Id w3_r1.senderId
                    , sender = migrate_AtChat_User_FrontendUser w3_r1.sender
                    , sentAt = w3_r1.sentAt
                    , id = migrate_AtChat_Id_Viewing_DmId w3_r1.id
                    , content = migrate_AtChat_Encryption_EncryptedData w3_r1.content
                    , threadRoute = migrate_AtChat_Message_ThreadRouteWithRepliedTo w3_r1.threadRoute
                    , fileHashes = w3_r1.fileHashes
                    , repliedToData = migrate_AtChat_Protocol_RepliedToData w3_r1.repliedToData
                    }
                 )
                    w3_x0
                )

        Evergreen.V64.AtChat.Protocol.Server_SendEncryptedEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V65.AtChat.Protocol.Server_SendEncryptedEditMessage
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Id_Viewing_DmId w3_x2)
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x3)
                w3_x4
                (migrate_AtChat_Encryption_EncryptedData w3_x5)

        Evergreen.V64.AtChat.Protocol.Server_DisableE2ee w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Protocol.Server_DisableE2ee
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Id_Viewing_DmId w3_x2)


migrate_Install_Types_Contents : Evergreen.V64.Install.Types.Contents -> Evergreen.V65.Install.Types.Contents
migrate_Install_Types_Contents old =
    case old of
        Evergreen.V64.Install.Types.EfiSystem ->
            Evergreen.V65.Install.Types.EfiSystem

        Evergreen.V64.Install.Types.Ntfs ->
            Evergreen.V65.Install.Types.Ntfs

        Evergreen.V64.Install.Types.BitLocker ->
            Evergreen.V65.Install.Types.BitLocker

        Evergreen.V64.Install.Types.Ext4 ->
            Evergreen.V65.Install.Types.Ext4

        Evergreen.V64.Install.Types.Btrfs ->
            Evergreen.V65.Install.Types.Btrfs

        Evergreen.V64.Install.Types.Fat ->
            Evergreen.V65.Install.Types.Fat

        Evergreen.V64.Install.Types.Swap ->
            Evergreen.V65.Install.Types.Swap

        Evergreen.V64.Install.Types.Luks ->
            Evergreen.V65.Install.Types.Luks

        Evergreen.V64.Install.Types.MicrosoftReserved ->
            Evergreen.V65.Install.Types.MicrosoftReserved

        Evergreen.V64.Install.Types.WindowsRecovery ->
            Evergreen.V65.Install.Types.WindowsRecovery

        Evergreen.V64.Install.Types.ElmOsData ->
            Evergreen.V65.Install.Types.ElmOsData

        Evergreen.V64.Install.Types.ElmOsTools ->
            Evergreen.V65.Install.Types.ElmOsTools

        Evergreen.V64.Install.Types.Empty ->
            Evergreen.V65.Install.Types.Empty

        Evergreen.V64.Install.Types.Other ->
            Evergreen.V65.Install.Types.Other


migrate_AtChat_Drawing_Drawing :
    (old_userId -> new_userId)
    -> Evergreen.V64.AtChat.Drawing.Drawing old_userId
    -> Evergreen.V65.AtChat.Drawing.Drawing new_userId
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
    -> Evergreen.V64.AtChat.MessageArray.MessageArray old_messageId old_userId old_channelId
    -> Evergreen.V65.AtChat.MessageArray.MessageArray new_messageId new_userId new_channelId
migrate_AtChat_MessageArray_MessageArray migrate_userId migrate_channelId old =
    case old of
        Evergreen.V64.AtChat.MessageArray.MessageArray w3_x0 ->
            Evergreen.V65.AtChat.MessageArray.MessageArray
                ((\w3_r1 ->
                    { start = w3_r1.start
                    , end = w3_r1.end
                    , runs = Array.map (migrate_AtChat_MessageArray_Run migrate_userId migrate_channelId) w3_r1.runs
                    }
                 )
                    w3_x0
                )


migrate_AtChat_VisibleMessages_VisibleMessages :
    Evergreen.V59.AtChat.VisibleMessages.VisibleMessages old_messageId
    -> Evergreen.V65.AtChat.VisibleMessages.VisibleMessages new_messageId
migrate_AtChat_VisibleMessages_VisibleMessages old =
    { oldest = migrate_AtChat_Id_Id old.oldest
    , count = old.count
    , loadingMessages = old.loadingMessages
    }


migrate_AtChat_DmChannel_E2eeStatus :
    Evergreen.V64.AtChat.DmChannel.E2eeStatus
    -> Evergreen.V65.AtChat.DmChannel.E2eeStatus
migrate_AtChat_DmChannel_E2eeStatus old =
    case old of
        Evergreen.V64.AtChat.DmChannel.E2eeDisabled w3_x0 ->
            Evergreen.V65.AtChat.DmChannel.E2eeDisabled
                (Maybe.map (\( w3_t2_0, w3_t2_1 ) -> ( migrate_AtChat_Id_Id w3_t2_0, w3_t2_1 )) w3_x0)

        Evergreen.V64.AtChat.DmChannel.E2eeRequestedBy w3_x0 ->
            Evergreen.V65.AtChat.DmChannel.E2eeRequestedBy
                ((\( w3_t1_0, w3_t1_1 ) -> ( migrate_AtChat_Id_Id w3_t1_0, w3_t1_1 )) w3_x0)

        Evergreen.V64.AtChat.DmChannel.E2eeDeclinedBy w3_x0 ->
            Evergreen.V65.AtChat.DmChannel.E2eeDeclinedBy (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V64.AtChat.DmChannel.E2eeEnabled w3_x0 ->
            Evergreen.V65.AtChat.DmChannel.E2eeEnabled (migrate_AtChat_DmChannel_E2eeEnabledData w3_x0)


migrate_AtChat_Game_MatchData : Evergreen.V64.AtChat.Game.MatchData -> Evergreen.V65.AtChat.Game.MatchData
migrate_AtChat_Game_MatchData old =
    case old of
        Evergreen.V64.AtChat.Game.MatchData w3_x0 ->
            Evergreen.V65.AtChat.Game.MatchData
                ((\w3_r1 ->
                    { data = migrate_AtChat_Game_FrontendGameData w3_r1.data
                    , publicLink = Maybe.map migrate_AtChat_SecretId_SecretId w3_r1.publicLink
                    }
                 )
                    w3_x0
                )

        Evergreen.V64.AtChat.Game.MatchNotLoaded w3_x0 ->
            Evergreen.V65.AtChat.Game.MatchNotLoaded (migrate_AtChat_Message_GameType w3_x0)


migrate_AtChat_Id_ThreadRouteWithMaybeMessage :
    Evergreen.V59.AtChat.Id.ThreadRouteWithMaybeMessage
    -> Evergreen.V65.AtChat.Id.ThreadRouteWithMaybeMessage
migrate_AtChat_Id_ThreadRouteWithMaybeMessage old =
    case old of
        Evergreen.V59.AtChat.Id.NoThreadWithMaybeMessage w3_x0 ->
            Evergreen.V65.AtChat.Id.NoThreadWithMaybeMessage (Maybe.map migrate_AtChat_Id_Id w3_x0)

        Evergreen.V59.AtChat.Id.ViewThreadWithMaybeMessage w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Id.ViewThreadWithMaybeMessage
                (migrate_AtChat_Id_Id w3_x0)
                (Maybe.map migrate_AtChat_Id_Id w3_x1)


migrate_AtChat_Thread_FrontendThread :
    Evergreen.V64.AtChat.Thread.FrontendThread
    -> Evergreen.V65.AtChat.Thread.FrontendThread
migrate_AtChat_Thread_FrontendThread old =
    { messages = migrate_AtChat_MessageArray_MessageArray migrate_AtChat_Id_Id migrate_AtChat_Id_Id old.messages
    , visibleMessages = migrate_AtChat_VisibleMessages_VisibleMessages old.visibleMessages
    , dateDividerDrawings =
        SeqDict.map
            (\_ -> migrate_AtChat_Drawing_Drawing migrate_AtChat_Id_Id)
            old.dateDividerDrawings
    }


migrate_AtChat_LocalState_AdminData :
    Evergreen.V64.AtChat.LocalState.AdminData
    -> Evergreen.V65.AtChat.LocalState.AdminData
migrate_AtChat_LocalState_AdminData old =
    { users =
        migrate_AtChat_LocalState_AdminDataStatus
            (migrate_NonemptyDict_NonemptyDict migrate_AtChat_Id_Id migrate_AtChat_User_BackendUser)
            old.users
    , emailNotificationsEnabled = old.emailNotificationsEnabled
    , twoFactorAuthentication =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                (SeqDict.toList old.twoFactorAuthentication)
            )
    , privateVapidKey = migrate_AtChat_LocalState_PrivateVapidKey old.privateVapidKey
    , openRouterKey = old.openRouterKey
    , notifyAdminsToken = old.notifyAdminsToken
    , notifyAdminsBotUserId = Maybe.map migrate_AtChat_Id_Id old.notifyAdminsBotUserId
    , postmarkKey = old.postmarkKey
    , dmChannels =
        migrate_AtChat_LocalState_AdminDataStatus
            (\w3_e1 ->
                SeqDict.fromList
                    (List.map
                        (\( w3_p2_k, w3_p2_v ) ->
                            ( migrate_AtChat_DmChannelId_DmChannelId w3_p2_k
                            , migrate_AtChat_LocalState_AdminData_DmChannel w3_p2_v
                            )
                        )
                        (SeqDict.toList w3_e1)
                    )
            )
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
            (\w3_e1 ->
                SeqDict.fromList
                    (List.map
                        (\( w3_p2_k, w3_p2_v ) ->
                            ( migrate_AtChat_Id_Id w3_p2_k, migrate_AtChat_LocalState_AdminData_Guild w3_p2_v )
                        )
                        (SeqDict.toList w3_e1)
                    )
            )
            old.guilds
    , deletedGuilds =
        migrate_AtChat_LocalState_AdminDataStatus
            (\w3_e1 ->
                SeqDict.fromList
                    (List.map
                        (\( w3_p2_k, w3_p2_v ) ->
                            ( migrate_AtChat_Id_Id w3_p2_k, migrate_AtChat_LocalState_AdminData_DeletedGuild w3_p2_v )
                        )
                        (SeqDict.toList w3_e1)
                    )
            )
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
    , toBackendLogs =
        migrate_AtChat_LocalState_AdminDataStatus
            (Array.map migrate_AtChat_ToBackendLog_ToBackendLogData)
            old.toBackendLogs
    , backendMsgLogs = migrate_AtChat_LocalState_AdminDataStatus identity old.backendMsgLogs
    , vulnerabilityChecks = old.vulnerabilityChecks
    , serverSecretRefreshedAt = migrate_AtChat_LocalState_ServerSecretStatus old.serverSecretRefreshedAt
    , lastBackup = Maybe.map migrate_AtChat_LocalState_LastBackup old.lastBackup
    , websocketCloseEvents =
        migrate_AtChat_LocalState_AdminDataStatus
            (Array.map migrate_AtChat_LocalState_WebsocketClosedEvent)
            old.websocketCloseEvents
    , orphanedFiles = migrate_AtChat_LocalState_AdminDataStatus identity old.orphanedFiles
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
    Evergreen.V64.AtChat.LocalState.DiscordCategory
    -> Evergreen.V65.AtChat.LocalState.DiscordCategory
migrate_AtChat_LocalState_DiscordCategory old =
    { name = old.name
    , position = old.position
    }


migrate_AtChat_LocalState_DiscordFrontendChannel :
    Evergreen.V64.AtChat.LocalState.DiscordFrontendChannel
    -> Evergreen.V65.AtChat.LocalState.DiscordFrontendChannel
migrate_AtChat_LocalState_DiscordFrontendChannel old =
    { name = old.name
    , description = old.description
    , isForum = old.isForum
    , messages = migrate_AtChat_MessageArray_MessageArray identity identity old.messages
    , visibleMessages = migrate_AtChat_VisibleMessages_VisibleMessages old.visibleMessages
    , threads =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_Thread_DiscordFrontendThread w3_p1_v )
                )
                (SeqDict.toList old.threads)
            )
    , dateDividerDrawings = SeqDict.map (\_ -> migrate_AtChat_Drawing_Drawing identity) old.dateDividerDrawings
    , permissionOverwrites = old.permissionOverwrites
    , position = old.position
    , parentId = old.parentId
    }


migrate_AtChat_LocalState_DiscordRole :
    Evergreen.V64.AtChat.LocalState.DiscordRole
    -> Evergreen.V65.AtChat.LocalState.DiscordRole
migrate_AtChat_LocalState_DiscordRole old =
    { name = old.name
    , description = old.description
    , permissions = old.permissions
    }


migrate_AtChat_Thread_LastTypedAt :
    (old_channelId -> new_channelId)
    -> Evergreen.V64.AtChat.Thread.LastTypedAt old_channelId
    -> Evergreen.V65.AtChat.Thread.LastTypedAt new_channelId
migrate_AtChat_Thread_LastTypedAt migrate_channelId old =
    { channelId = migrate_channelId old.channelId
    , threadRoute = migrate_AtChat_Id_ThreadRouteWithMaybeMessage old.threadRoute
    , time = old.time
    }


migrate_AtChat_LocalState_FrontendChannel :
    Evergreen.V64.AtChat.LocalState.FrontendChannel
    -> Evergreen.V65.AtChat.LocalState.FrontendChannel
migrate_AtChat_LocalState_FrontendChannel old =
    { createdAt = old.createdAt
    , createdBy = migrate_AtChat_Id_Id old.createdBy
    , name = old.name
    , description = old.description
    , messages = migrate_AtChat_MessageArray_MessageArray migrate_AtChat_Id_Id migrate_AtChat_Id_Id old.messages
    , visibleMessages = migrate_AtChat_VisibleMessages_VisibleMessages old.visibleMessages
    , isArchived = Maybe.map migrate_AtChat_LocalState_Archived old.isArchived
    , threads =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_Thread_FrontendThread w3_p1_v )
                )
                (SeqDict.toList old.threads)
            )
    , dateDividerDrawings =
        SeqDict.map
            (\_ -> migrate_AtChat_Drawing_Drawing migrate_AtChat_Id_Id)
            old.dateDividerDrawings
    , games =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_Game_MatchData w3_p1_v ))
                (SeqDict.toList old.games)
            )
    }


migrate_AtChat_LocalState_GuildMember :
    Evergreen.V64.AtChat.LocalState.GuildMember
    -> Evergreen.V65.AtChat.LocalState.GuildMember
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


migrate_AtChat_SecretId_SecretId :
    Evergreen.V59.AtChat.SecretId.SecretId old_a
    -> Evergreen.V59.AtChat.SecretId.SecretId new_a
migrate_AtChat_SecretId_SecretId old =
    case old of
        Evergreen.V59.AtChat.SecretId.SecretId w3_x0 ->
            Evergreen.V59.AtChat.SecretId.SecretId w3_x0


migrate_AtChat_Thread_SlackFrontendThread :
    Evergreen.V64.AtChat.Thread.SlackFrontendThread
    -> Evergreen.V65.AtChat.Thread.SlackFrontendThread
migrate_AtChat_Thread_SlackFrontendThread old =
    migrate_AtChat_Thread_FrontendGenericThread identity identity old


migrate_AtChat_LocalState_SlackFrontendChannel :
    Evergreen.V64.AtChat.LocalState.SlackFrontendChannel
    -> Evergreen.V65.AtChat.LocalState.SlackFrontendChannel
migrate_AtChat_LocalState_SlackFrontendChannel old =
    { name = old.name
    , isPrivate = old.isPrivate
    , messages = migrate_AtChat_MessageArray_MessageArray identity identity old.messages
    , visibleMessages = migrate_AtChat_VisibleMessages_VisibleMessages old.visibleMessages
    , threads =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_Thread_SlackFrontendThread w3_p1_v )
                )
                (SeqDict.toList old.threads)
            )
    }


migrate_AtChat_TextEditor_EditChange :
    Evergreen.V59.AtChat.TextEditor.EditChange
    -> Evergreen.V65.AtChat.TextEditor.EditChange
migrate_AtChat_TextEditor_EditChange old =
    case old of
        Evergreen.V59.AtChat.TextEditor.Edit_TypedText w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.TextEditor.Edit_TypedText w3_x0 w3_x1


migrate_AtChat_LinkedAndOtherDiscordUsers_LinkedAndOtherDiscordUsers :
    Evergreen.V64.AtChat.LinkedAndOtherDiscordUsers.LinkedAndOtherDiscordUsers
    -> Evergreen.V65.AtChat.LinkedAndOtherDiscordUsers.LinkedAndOtherDiscordUsers
migrate_AtChat_LinkedAndOtherDiscordUsers_LinkedAndOtherDiscordUsers old =
    case old of
        Evergreen.V64.AtChat.LinkedAndOtherDiscordUsers.LinkedAndOtherDiscordUsers w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.LinkedAndOtherDiscordUsers.LinkedAndOtherDiscordUsers
                (SeqDict.map (\_ -> migrate_AtChat_UserSession_DiscordFrontendUser) w3_x0)
                (SeqDict.map (\_ -> migrate_AtChat_LinkedAndOtherDiscordUsers_DiscordFrontendCurrentUser) w3_x1)


migrate_AtChat_User_FrontendCurrentUser :
    Evergreen.V64.AtChat.User.FrontendCurrentUser
    -> Evergreen.V65.AtChat.User.FrontendCurrentUser
migrate_AtChat_User_FrontendCurrentUser old =
    { name = old.name
    , color = old.color
    , isAdmin = old.isAdmin
    , email = old.email
    , recentLoginEmails = old.recentLoginEmails
    , lastLogPageViewed = migrate_AtChat_Id_Id old.lastLogPageViewed
    , createdAt = old.createdAt
    , emailNotifications = migrate_AtChat_User_EmailNotifications old.emailNotifications
    , embedVisibility = migrate_AtChat_User_EmbedVisibility old.embedVisibility
    , deletedMessageVisibility = migrate_AtChat_User_DeletedMessageVisibility old.deletedMessageVisibility
    , lastEmailNotification = old.lastEmailNotification
    , lastViewedMessage =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_AnyGuildOrDmId w3_p1_k, migrate_AtChat_Id_Id w3_p1_v ))
                (SeqDict.toList old.lastViewedMessage)
            )
    , lastViewedThreadMessage =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( (\( w3_t2_0, w3_t2_1 ) ->
                        ( migrate_AtChat_Id_AnyGuildOrDmId w3_t2_0, migrate_AtChat_Id_Id w3_t2_1 )
                      )
                        w3_p1_k
                    , migrate_AtChat_Id_Id w3_p1_v
                    )
                )
                (SeqDict.toList old.lastViewedThreadMessage)
            )
    , lastDmViewed = migrate_AtChat_User_LastDmViewed old.lastDmViewed
    , lastChannelViewed =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k
                    , (\( w3_t2_0, w3_t2_1 ) -> ( migrate_AtChat_Id_Id w3_t2_0, migrate_AtChat_Id_ThreadRoute w3_t2_1 ))
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.lastChannelViewed)
            )
    , lastDiscordChannelViewed =
        SeqDict.map
            (\_ -> \( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_AtChat_Id_ThreadRoute w3_t2_1 ))
            old.lastDiscordChannelViewed
    , lastSlackChannelViewed =
        SeqDict.map
            (\_ -> \( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_AtChat_Id_ThreadRoute w3_t2_1 ))
            old.lastSlackChannelViewed
    , icon = old.icon
    , notifyOnAllMessages = SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList old.notifyOnAllMessages))
    , discordNotifyOnAllMessages = old.discordNotifyOnAllMessages
    , slackNotifyOnAllMessages = old.slackNotifyOnAllMessages
    , directMentions =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k
                    , migrate_NonemptyDict_NonemptyDict
                        (\( w3_t3_0, w3_t3_1 ) ->
                            ( migrate_AtChat_Id_Id w3_t3_0, migrate_AtChat_Id_ThreadRoute w3_t3_1 )
                        )
                        identity
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.directMentions)
            )
    , discordDirectMentions =
        SeqDict.map
            (\_ ->
                migrate_NonemptyDict_NonemptyDict
                    (\( w3_t3_0, w3_t3_1 ) -> ( w3_t3_0, migrate_AtChat_Id_ThreadRoute w3_t3_1 ))
                    identity
            )
            old.discordDirectMentions
    , slackDirectMentions =
        SeqDict.map
            (\_ ->
                migrate_NonemptyDict_NonemptyDict
                    (\( w3_t3_0, w3_t3_1 ) -> ( w3_t3_0, migrate_AtChat_Id_ThreadRoute w3_t3_1 ))
                    identity
            )
            old.slackDirectMentions
    , lastPushNotification = old.lastPushNotification
    , linkDiscordAcknowledgementIsChecked = old.linkDiscordAcknowledgementIsChecked
    , linkSlackAcknowledgementIsChecked = old.linkSlackAcknowledgementIsChecked
    , domainWhitelist = SeqSet.fromList (List.map migrate_AtChat_RichText_Domain (SeqSet.toList old.domainWhitelist))
    , emojiConfig = migrate_AtChat_Emoji_EmojiConfig old.emojiConfig
    , availableStickers = SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList old.availableStickers))
    , availableCustomEmojis = SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList old.availableCustomEmojis))
    , muteSettings = migrate_AtChat_MuteSettings_Model old.muteSettings
    , publicKey = old.publicKey
    , e2eeRisksAccepted = old.e2eeRisksAccepted
    , deleteAccountAt = old.deleteAccountAt
    , guildOrder = List.map migrate_AtChat_Id_AnyGuildId old.guildOrder
    }


migrate_AtChat_User_FrontendUser : Evergreen.V64.AtChat.User.FrontendUser -> Evergreen.V65.AtChat.User.FrontendUser
migrate_AtChat_User_FrontendUser old =
    { name = old.name
    , color = old.color
    , icon = old.icon
    , publicKey = old.publicKey
    }


migrate_AtChat_UserSession_SlackFrontendUser :
    Evergreen.V64.AtChat.UserSession.SlackFrontendUser
    -> Evergreen.V65.AtChat.UserSession.SlackFrontendUser
migrate_AtChat_UserSession_SlackFrontendUser old =
    { name = old.name
    , icon = old.icon
    , color = old.color
    , teamId = old.teamId
    }


migrate_AtChat_UserSession_UserSession :
    Evergreen.V64.AtChat.UserSession.UserSession
    -> Evergreen.V65.AtChat.UserSession.UserSession
migrate_AtChat_UserSession_UserSession old =
    { userId = migrate_AtChat_Id_Id old.userId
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
    Evergreen.V64.AtChat.UserSession.Viewing
    -> Evergreen.V65.AtChat.UserSession.Viewing
migrate_AtChat_UserSession_Viewing old =
    case old of
        Evergreen.V64.AtChat.UserSession.Viewing_Dm w3_x0 ->
            Evergreen.V65.AtChat.UserSession.Viewing_Dm (migrate_AtChat_UserSession_Viewing_DmData w3_x0)

        Evergreen.V64.AtChat.UserSession.Viewing_DmThread w3_x0 ->
            Evergreen.V65.AtChat.UserSession.Viewing_DmThread (migrate_AtChat_UserSession_Viewing_DmThreadData w3_x0)

        Evergreen.V64.AtChat.UserSession.Viewing_DiscordDm w3_x0 ->
            Evergreen.V65.AtChat.UserSession.Viewing_DiscordDm (migrate_AtChat_UserSession_Viewing_DiscordDmData w3_x0)

        Evergreen.V64.AtChat.UserSession.Viewing_Channel w3_x0 ->
            Evergreen.V65.AtChat.UserSession.Viewing_Channel (migrate_AtChat_UserSession_Viewing_ChannelData w3_x0)

        Evergreen.V64.AtChat.UserSession.Viewing_ChannelThread w3_x0 ->
            Evergreen.V65.AtChat.UserSession.Viewing_ChannelThread
                (migrate_AtChat_UserSession_Viewing_ChannelThreadData w3_x0)

        Evergreen.V64.AtChat.UserSession.Viewing_DiscordChannel w3_x0 ->
            Evergreen.V65.AtChat.UserSession.Viewing_DiscordChannel
                (migrate_AtChat_UserSession_Viewing_DiscordChannelData w3_x0)

        Evergreen.V64.AtChat.UserSession.Viewing_DiscordChannelThread w3_x0 ->
            Evergreen.V65.AtChat.UserSession.Viewing_DiscordChannelThread
                (migrate_AtChat_UserSession_Viewing_DiscordChannelThreadData w3_x0)

        Evergreen.V64.AtChat.UserSession.Viewing_SlackChannel w3_x0 ->
            Evergreen.V65.AtChat.UserSession.Viewing_SlackChannel
                (migrate_AtChat_UserSession_Viewing_SlackChannelData w3_x0)

        Evergreen.V64.AtChat.UserSession.Viewing_SlackChannelThread w3_x0 ->
            Evergreen.V65.AtChat.UserSession.Viewing_SlackChannelThread
                (migrate_AtChat_UserSession_Viewing_SlackChannelThreadData w3_x0)

        Evergreen.V64.AtChat.UserSession.Viewing_SlackDm w3_x0 ->
            Evergreen.V65.AtChat.UserSession.Viewing_SlackDm (migrate_AtChat_UserSession_Viewing_SlackDmData w3_x0)

        Evergreen.V64.AtChat.UserSession.Viewing_SlackDmThread w3_x0 ->
            Evergreen.V65.AtChat.UserSession.Viewing_SlackDmThread
                (migrate_AtChat_UserSession_Viewing_SlackDmThreadData w3_x0)

        Evergreen.V64.AtChat.UserSession.Viewing_None ->
            Evergreen.V65.AtChat.UserSession.Viewing_None

        Evergreen.V64.AtChat.UserSession.Viewing_Overview ->
            Evergreen.V65.AtChat.UserSession.Viewing_Overview


migrate_AtChat_UserSession_NotificationMode :
    Evergreen.V64.AtChat.UserSession.NotificationMode
    -> Evergreen.V65.AtChat.UserSession.NotificationMode
migrate_AtChat_UserSession_NotificationMode old =
    case old of
        Evergreen.V64.AtChat.UserSession.NoNotifications ->
            Evergreen.V65.AtChat.UserSession.NoNotifications

        Evergreen.V64.AtChat.UserSession.NotifyWhenRunning ->
            Evergreen.V65.AtChat.UserSession.NotifyWhenRunning

        Evergreen.V64.AtChat.UserSession.PushNotifications ->
            Evergreen.V65.AtChat.UserSession.PushNotifications


migrate_AtChat_Call_LocalChange : Evergreen.V59.AtChat.Call.LocalChange -> Evergreen.V65.AtChat.Call.LocalChange
migrate_AtChat_Call_LocalChange old =
    case old of
        Evergreen.V59.AtChat.Call.Local_Leave w3_x0 ->
            Evergreen.V65.AtChat.Call.Local_Leave w3_x0

        Evergreen.V59.AtChat.Call.Local_SetRemoteCallData w3_x0 ->
            Evergreen.V65.AtChat.Call.Local_SetRemoteCallData (migrate_AtChat_Call_RemoteCallData w3_x0)

        Evergreen.V59.AtChat.Call.Local_RequestRecording ->
            Evergreen.V65.AtChat.Call.Local_RequestRecording

        Evergreen.V59.AtChat.Call.Local_AnswerRecording w3_x0 ->
            Evergreen.V65.AtChat.Call.Local_AnswerRecording w3_x0

        Evergreen.V59.AtChat.Call.Local_CancelRecording ->
            Evergreen.V65.AtChat.Call.Local_CancelRecording


migrate_AtChat_DmChannel_LoadedMessages :
    Evergreen.V64.AtChat.DmChannel.LoadedMessages
    -> Evergreen.V65.AtChat.DmChannel.LoadedMessages
migrate_AtChat_DmChannel_LoadedMessages old =
    { messages =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k
                    , migrate_AtChat_Message_Message migrate_AtChat_Id_Id migrate_AtChat_Id_Id w3_p1_v
                    )
                )
                (SeqDict.toList old.messages)
            )
    , repliedToMatches =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_Game_LoadedMatch w3_p1_v ))
                (SeqDict.toList old.repliedToMatches)
            )
    }


migrate_AtChat_Drawing_AnchorType : Evergreen.V64.AtChat.Drawing.AnchorType -> Evergreen.V65.AtChat.Drawing.AnchorType
migrate_AtChat_Drawing_AnchorType old =
    case old of
        Evergreen.V64.AtChat.Drawing.MessageAnchor w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Drawing.MessageAnchor
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x0)
                (migrate_AtChat_Drawing_MessageAnchor w3_x1)

        Evergreen.V64.AtChat.Drawing.DateDividerAnchor w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Drawing.DateDividerAnchor (migrate_AtChat_Id_ThreadRoute w3_x0) w3_x1


migrate_AtChat_Drawing_LocalChange :
    Evergreen.V64.AtChat.Drawing.LocalChange
    -> Evergreen.V65.AtChat.Drawing.LocalChange
migrate_AtChat_Drawing_LocalChange old =
    case old of
        Evergreen.V64.AtChat.Drawing.StartStroke w3_x0 ->
            Evergreen.V65.AtChat.Drawing.StartStroke w3_x0

        Evergreen.V64.AtChat.Drawing.ContinueStroke w3_x0 ->
            Evergreen.V65.AtChat.Drawing.ContinueStroke w3_x0

        Evergreen.V64.AtChat.Drawing.EndStroke w3_x0 ->
            Evergreen.V65.AtChat.Drawing.EndStroke w3_x0

        Evergreen.V64.AtChat.Drawing.UndoStroke ->
            Evergreen.V65.AtChat.Drawing.UndoStroke

        Evergreen.V64.AtChat.Drawing.RedoStroke ->
            Evergreen.V65.AtChat.Drawing.RedoStroke


migrate_AtChat_Emoji_EmojiOrCustomEmoji :
    Evergreen.V59.AtChat.Emoji.EmojiOrCustomEmoji
    -> Evergreen.V65.AtChat.Emoji.EmojiOrCustomEmoji
migrate_AtChat_Emoji_EmojiOrCustomEmoji old =
    case old of
        Evergreen.V59.AtChat.Emoji.EmojiOrCustomEmoji_Emoji w3_x0 ->
            Evergreen.V65.AtChat.Emoji.EmojiOrCustomEmoji_Emoji (migrate_AtChat_Emoji_UnicodeEmoji w3_x0)

        Evergreen.V59.AtChat.Emoji.EmojiOrCustomEmoji_CustomEmoji w3_x0 ->
            Evergreen.V65.AtChat.Emoji.EmojiOrCustomEmoji_CustomEmoji (migrate_AtChat_Id_Id w3_x0)


migrate_AtChat_Emoji_SkinTone : Evergreen.V59.AtChat.Emoji.SkinTone -> Evergreen.V65.AtChat.Emoji.SkinTone
migrate_AtChat_Emoji_SkinTone old =
    case old of
        Evergreen.V59.AtChat.Emoji.SkinTone1 ->
            Evergreen.V65.AtChat.Emoji.SkinTone1

        Evergreen.V59.AtChat.Emoji.SkinTone2 ->
            Evergreen.V65.AtChat.Emoji.SkinTone2

        Evergreen.V59.AtChat.Emoji.SkinTone3 ->
            Evergreen.V65.AtChat.Emoji.SkinTone3

        Evergreen.V59.AtChat.Emoji.SkinTone4 ->
            Evergreen.V65.AtChat.Emoji.SkinTone4

        Evergreen.V59.AtChat.Emoji.SkinTone5 ->
            Evergreen.V65.AtChat.Emoji.SkinTone5


migrate_AtChat_Encryption_EncryptedData :
    Evergreen.V59.AtChat.Encryption.EncryptedData old_a
    -> Evergreen.V59.AtChat.Encryption.EncryptedData new_a
migrate_AtChat_Encryption_EncryptedData old =
    case old of
        Evergreen.V59.AtChat.Encryption.EncryptedData w3_x0 ->
            Evergreen.V59.AtChat.Encryption.EncryptedData w3_x0


migrate_AtChat_Game_LocalChange : Evergreen.V64.AtChat.Game.LocalChange -> Evergreen.V65.AtChat.Game.LocalChange
migrate_AtChat_Game_LocalChange old =
    case old of
        Evergreen.V64.AtChat.Game.CreatePublicLink w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Game.CreatePublicLink
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_SecretId_SecretId w3_x1)

        Evergreen.V64.AtChat.Game.LoadMatch w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Game.LoadMatch
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_Game_LoadedMatch w3_x1)

        Evergreen.V64.AtChat.Game.LocalChange_Go w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Game.LocalChange_Go (migrate_AtChat_Id_Id w3_x0) (migrate_AtChat_Go_LocalChange w3_x1)

        Evergreen.V64.AtChat.Game.LocalChange_WordSpellingGame w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Game.LocalChange_WordSpellingGame
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_WordSpellingGame_LocalChange w3_x1)

        Evergreen.V64.AtChat.Game.LocalChange_SheepGame w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Game.LocalChange_SheepGame
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_SheepGame_LocalChange w3_x1)


migrate_AtChat_Id_AnyGuildId : Evergreen.V59.AtChat.Id.AnyGuildId -> Evergreen.V65.AtChat.Id.AnyGuildId
migrate_AtChat_Id_AnyGuildId old =
    case old of
        Evergreen.V59.AtChat.Id.AnyGuild_Guild w3_x0 ->
            Evergreen.V65.AtChat.Id.AnyGuild_Guild (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V59.AtChat.Id.AnyGuild_Discord w3_x0 ->
            Evergreen.V65.AtChat.Id.AnyGuild_Discord w3_x0

        Evergreen.V59.AtChat.Id.AnyGuild_Slack w3_x0 ->
            Evergreen.V65.AtChat.Id.AnyGuild_Slack w3_x0


migrate_AtChat_Id_AnyGuildOrDmId : Evergreen.V59.AtChat.Id.AnyGuildOrDmId -> Evergreen.V65.AtChat.Id.AnyGuildOrDmId
migrate_AtChat_Id_AnyGuildOrDmId old =
    case old of
        Evergreen.V59.AtChat.Id.GuildOrDmId w3_x0 ->
            Evergreen.V65.AtChat.Id.GuildOrDmId (migrate_AtChat_Id_GuildOrDmId w3_x0)

        Evergreen.V59.AtChat.Id.DiscordGuildOrDmId w3_x0 ->
            Evergreen.V65.AtChat.Id.DiscordGuildOrDmId (migrate_AtChat_Id_DiscordGuildOrDmId w3_x0)

        Evergreen.V59.AtChat.Id.SlackGuildOrDmId w3_x0 ->
            Evergreen.V65.AtChat.Id.SlackGuildOrDmId (migrate_AtChat_Id_SlackGuildOrDmId w3_x0)


migrate_AtChat_Id_DiscordGuildOrDmId :
    Evergreen.V59.AtChat.Id.DiscordGuildOrDmId
    -> Evergreen.V65.AtChat.Id.DiscordGuildOrDmId
migrate_AtChat_Id_DiscordGuildOrDmId old =
    case old of
        Evergreen.V59.AtChat.Id.DiscordGuildOrDmId_Guild w3_x0 ->
            Evergreen.V65.AtChat.Id.DiscordGuildOrDmId_Guild (migrate_AtChat_Id_Viewing_DiscordChannelId w3_x0)

        Evergreen.V59.AtChat.Id.DiscordGuildOrDmId_Dm w3_x0 ->
            Evergreen.V65.AtChat.Id.DiscordGuildOrDmId_Dm (migrate_AtChat_Id_Viewing_DiscordDmId w3_x0)


migrate_AtChat_Id_SlackGuildOrDmId :
    Evergreen.V59.AtChat.Id.SlackGuildOrDmId
    -> Evergreen.V65.AtChat.Id.SlackGuildOrDmId
migrate_AtChat_Id_SlackGuildOrDmId old =
    case old of
        Evergreen.V59.AtChat.Id.SlackGuildOrDmId_Workspace w3_x0 ->
            Evergreen.V65.AtChat.Id.SlackGuildOrDmId_Workspace (migrate_AtChat_Id_Viewing_SlackChannelId w3_x0)

        Evergreen.V59.AtChat.Id.SlackGuildOrDmId_Dm w3_x0 ->
            Evergreen.V65.AtChat.Id.SlackGuildOrDmId_Dm (migrate_AtChat_Id_Viewing_SlackDmId w3_x0)


migrate_AtChat_Id_ThreadRoute : Evergreen.V59.AtChat.Id.ThreadRoute -> Evergreen.V65.AtChat.Id.ThreadRoute
migrate_AtChat_Id_ThreadRoute old =
    case old of
        Evergreen.V59.AtChat.Id.NoThread ->
            Evergreen.V65.AtChat.Id.NoThread

        Evergreen.V59.AtChat.Id.ViewThread w3_x0 ->
            Evergreen.V65.AtChat.Id.ViewThread (migrate_AtChat_Id_Id w3_x0)


migrate_AtChat_Id_ThreadRouteWithMessage :
    Evergreen.V59.AtChat.Id.ThreadRouteWithMessage
    -> Evergreen.V65.AtChat.Id.ThreadRouteWithMessage
migrate_AtChat_Id_ThreadRouteWithMessage old =
    case old of
        Evergreen.V59.AtChat.Id.NoThreadWithMessage w3_x0 ->
            Evergreen.V65.AtChat.Id.NoThreadWithMessage (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V59.AtChat.Id.ViewThreadWithMessage w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Id.ViewThreadWithMessage (migrate_AtChat_Id_Id w3_x0) (migrate_AtChat_Id_Id w3_x1)


migrate_AtChat_Id_Viewing_DiscordDmId :
    Evergreen.V59.AtChat.Id.Viewing_DiscordDmId
    -> Evergreen.V65.AtChat.Id.Viewing_DiscordDmId
migrate_AtChat_Id_Viewing_DiscordDmId old =
    { currentUserId = old.currentUserId
    , channelId = old.channelId
    }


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
    -> Evergreen.V64.AtChat.Message.Message old_messageId old_userId old_channelId
    -> Evergreen.V65.AtChat.Message.Message new_messageId new_userId new_channelId
migrate_AtChat_Message_Message migrate_userId migrate_channelId old =
    case old of
        Evergreen.V64.AtChat.Message.UserTextMessage w3_x0 ->
            Evergreen.V65.AtChat.Message.UserTextMessage
                (migrate_AtChat_Message_UserTextMessageData migrate_userId migrate_channelId w3_x0)

        Evergreen.V64.AtChat.Message.EncryptedUserTextMessage w3_x0 ->
            Evergreen.V65.AtChat.Message.EncryptedUserTextMessage
                (migrate_AtChat_Message_EncryptedUserTextMessageData migrate_userId w3_x0)

        Evergreen.V64.AtChat.Message.UserJoinedMessage w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Message.UserJoinedMessage
                w3_x0
                (migrate_userId w3_x1)
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) ->
                            ( migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_p1_k
                            , migrate_NonemptySet_NonemptySet migrate_userId w3_p1_v
                            )
                        )
                        (SeqDict.toList w3_x2)
                    )
                )
                (migrate_AtChat_Drawing_Drawing migrate_userId w3_x3)

        Evergreen.V64.AtChat.Message.DeletedMessage w3_x0 ->
            Evergreen.V65.AtChat.Message.DeletedMessage w3_x0

        Evergreen.V64.AtChat.Message.CallStarted w3_x0 ->
            Evergreen.V65.AtChat.Message.CallStarted (migrate_AtChat_Message_CallStartedData migrate_userId w3_x0)

        Evergreen.V64.AtChat.Message.GameStarted w3_x0 ->
            Evergreen.V65.AtChat.Message.GameStarted (migrate_AtChat_Message_GameStartedData migrate_userId w3_x0)


migrate_AtChat_Message_ThreadRouteWithRepliedTo :
    Evergreen.V64.AtChat.Message.ThreadRouteWithRepliedTo
    -> Evergreen.V65.AtChat.Message.ThreadRouteWithRepliedTo
migrate_AtChat_Message_ThreadRouteWithRepliedTo old =
    case old of
        Evergreen.V64.AtChat.Message.NoThreadWithRepliedTo w3_x0 ->
            Evergreen.V65.AtChat.Message.NoThreadWithRepliedTo (migrate_AtChat_Message_RepliedTo w3_x0)

        Evergreen.V64.AtChat.Message.ViewThreadWithRepliedTo w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Message.ViewThreadWithRepliedTo
                (migrate_AtChat_Id_Id w3_x0)
                (Maybe.map migrate_AtChat_Id_Id w3_x1)


migrate_AtChat_MuteSettings_IsMuted :
    Evergreen.V59.AtChat.MuteSettings.IsMuted
    -> Evergreen.V65.AtChat.MuteSettings.IsMuted
migrate_AtChat_MuteSettings_IsMuted old =
    case old of
        Evergreen.V59.AtChat.MuteSettings.IsNotMuted ->
            Evergreen.V65.AtChat.MuteSettings.IsNotMuted

        Evergreen.V59.AtChat.MuteSettings.IsPartiallyMuted ->
            Evergreen.V65.AtChat.MuteSettings.IsPartiallyMuted

        Evergreen.V59.AtChat.MuteSettings.IsFullyMuted ->
            Evergreen.V65.AtChat.MuteSettings.IsFullyMuted


migrate_AtChat_Pages_Admin_AdminChange :
    Evergreen.V64.AtChat.Pages.Admin.AdminChange
    -> Evergreen.V65.AtChat.Pages.Admin.AdminChange
migrate_AtChat_Pages_Admin_AdminChange old =
    case old of
        Evergreen.V64.AtChat.Pages.Admin.ChangeUsers w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.ChangeUsers
                ((\w3_r1 ->
                    { time = w3_r1.time
                    , changedUsers =
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Pages_Admin_EditedBackendUser w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_r1.changedUsers)
                            )
                    , newUsers = Array.map migrate_AtChat_Pages_Admin_EditedBackendUser w3_r1.newUsers
                    , deletedUsers = SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList w3_r1.deletedUsers))
                    }
                 )
                    w3_x0
                )

        Evergreen.V64.AtChat.Pages.Admin.LogPageChanged w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Pages.Admin.LogPageChanged
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (Array.map migrate_AtChat_LocalState_LogWithTime)
                    w3_x1
                )

        Evergreen.V64.AtChat.Pages.Admin.LoadUsers w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.LoadUsers
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (migrate_NonemptyDict_NonemptyDict migrate_AtChat_Id_Id migrate_AtChat_User_BackendUser)
                    w3_x0
                )

        Evergreen.V64.AtChat.Pages.Admin.LoadGuilds w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.LoadGuilds
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k, migrate_AtChat_LocalState_AdminData_Guild w3_p2_v )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x0
                )

        Evergreen.V64.AtChat.Pages.Admin.LoadDeletedGuilds w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.LoadDeletedGuilds
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_LocalState_AdminData_DeletedGuild w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x0
                )

        Evergreen.V64.AtChat.Pages.Admin.LoadDmChannels w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.LoadDmChannels
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_DmChannelId_DmChannelId w3_p2_k
                                    , migrate_AtChat_LocalState_AdminData_DmChannel w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x0
                )

        Evergreen.V64.AtChat.Pages.Admin.LoadDiscordGuilds w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.LoadDiscordGuilds
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DiscordGuild))
                    w3_x0
                )

        Evergreen.V64.AtChat.Pages.Admin.LoadDiscordDmChannels w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.LoadDiscordDmChannels
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DiscordDmChannel))
                    w3_x0
                )

        Evergreen.V64.AtChat.Pages.Admin.LoadDiscordUsers w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.LoadDiscordUsers
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordUserData_ForAdmin))
                    w3_x0
                )

        Evergreen.V64.AtChat.Pages.Admin.LoadSlackWorkspaces w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.LoadSlackWorkspaces
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_SlackWorkspace))
                    w3_x0
                )

        Evergreen.V64.AtChat.Pages.Admin.LoadSlackDmChannels w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.LoadSlackDmChannels
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_SlackDmChannel))
                    w3_x0
                )

        Evergreen.V64.AtChat.Pages.Admin.LoadSessions w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.LoadSessions
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_UserSession_UserSession))
                    w3_x0
                )

        Evergreen.V64.AtChat.Pages.Admin.LoadWebsocketCloseEvents w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.LoadWebsocketCloseEvents
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (Array.map migrate_AtChat_LocalState_WebsocketClosedEvent)
                    w3_x0
                )

        Evergreen.V64.AtChat.Pages.Admin.LoadOrphanedFiles w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.LoadOrphanedFiles
                (migrate_AtChat_UserSession_ToBeFilledInByBackend identity w3_x0)

        Evergreen.V64.AtChat.Pages.Admin.LoadToBackendLogs w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.LoadToBackendLogs
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (Array.map migrate_AtChat_ToBackendLog_ToBackendLogData)
                    w3_x0
                )

        Evergreen.V64.AtChat.Pages.Admin.LoadBackendMsgLogs w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.LoadBackendMsgLogs
                (migrate_AtChat_UserSession_ToBeFilledInByBackend identity w3_x0)

        Evergreen.V64.AtChat.Pages.Admin.SetEmailNotificationsEnabled w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.SetEmailNotificationsEnabled w3_x0

        Evergreen.V64.AtChat.Pages.Admin.SetSignupsEnabled w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.SetSignupsEnabled w3_x0

        Evergreen.V64.AtChat.Pages.Admin.SetDiscordLinkingEnabled w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.SetDiscordLinkingEnabled w3_x0

        Evergreen.V64.AtChat.Pages.Admin.SetDiscordLinkLimit w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.SetDiscordLinkLimit w3_x0

        Evergreen.V64.AtChat.Pages.Admin.SetSlackLinkingEnabled w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.SetSlackLinkingEnabled w3_x0

        Evergreen.V64.AtChat.Pages.Admin.SetSlackLinkLimit w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.SetSlackLinkLimit w3_x0

        Evergreen.V64.AtChat.Pages.Admin.SetPrivateVapidKey w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.SetPrivateVapidKey (migrate_AtChat_LocalState_PrivateVapidKey w3_x0)

        Evergreen.V64.AtChat.Pages.Admin.SetPublicVapidKey w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.SetPublicVapidKey w3_x0

        Evergreen.V64.AtChat.Pages.Admin.SetOpenRouterKey w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.SetOpenRouterKey w3_x0

        Evergreen.V64.AtChat.Pages.Admin.SetNotifyAdminsToken w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.SetNotifyAdminsToken w3_x0

        Evergreen.V64.AtChat.Pages.Admin.SetNotifyAdminsBotUserId w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.SetNotifyAdminsBotUserId (Maybe.map migrate_AtChat_Id_Id w3_x0)

        Evergreen.V64.AtChat.Pages.Admin.SetPostmarkKey w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.SetPostmarkKey w3_x0

        Evergreen.V64.AtChat.Pages.Admin.DeleteDiscordDmChannel w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.DeleteDiscordDmChannel w3_x0

        Evergreen.V64.AtChat.Pages.Admin.DeleteDiscordGuild w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.DeleteDiscordGuild w3_x0

        Evergreen.V64.AtChat.Pages.Admin.DeleteSlackWorkspace w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.DeleteSlackWorkspace w3_x0

        Evergreen.V64.AtChat.Pages.Admin.DeleteSlackDmChannel w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.DeleteSlackDmChannel w3_x0

        Evergreen.V64.AtChat.Pages.Admin.DeleteGuild w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.DeleteGuild (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V64.AtChat.Pages.Admin.RestoreGuild w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.RestoreGuild (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V64.AtChat.Pages.Admin.StartReloadingDiscordGuildChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Pages.Admin.StartReloadingDiscordGuildChannel w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V64.AtChat.Pages.Admin.StartReloadingDiscordDmChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Pages.Admin.StartReloadingDiscordDmChannel w3_x0 w3_x1 w3_x2

        Evergreen.V64.AtChat.Pages.Admin.ReloadDiscordGuild w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Pages.Admin.ReloadDiscordGuild
                w3_x0
                w3_x1
                (migrate_AtChat_UserSession_ToBeFilledInByBackend identity w3_x2)

        Evergreen.V64.AtChat.Pages.Admin.DisconnectClient w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Pages.Admin.DisconnectClient w3_x0 w3_x1

        Evergreen.V64.AtChat.Pages.Admin.DeleteSession w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.DeleteSession w3_x0

        Evergreen.V64.AtChat.Pages.Admin.RegenerateServerSecret w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.RegenerateServerSecret
                (migrate_AtChat_UserSession_ToBeFilledInByBackend identity w3_x0)

        Evergreen.V64.AtChat.Pages.Admin.DeleteOrphanedFiles w3_x0 ->
            Evergreen.V65.AtChat.Pages.Admin.DeleteOrphanedFiles
                (migrate_AtChat_UserSession_ToBeFilledInByBackend identity w3_x0)


migrate_AtChat_Protocol_ChannelDataToDecrypt :
    Evergreen.V64.AtChat.Protocol.ChannelDataToDecrypt
    -> Evergreen.V65.AtChat.Protocol.ChannelDataToDecrypt
migrate_AtChat_Protocol_ChannelDataToDecrypt old =
    { channel =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_Encryption_EncryptedData w3_p1_v )
                )
                (SeqDict.toList old.channel)
            )
    , threads =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k
                    , migrate_NonemptyDict_NonemptyDict
                        migrate_AtChat_Id_Id
                        migrate_AtChat_Encryption_EncryptedData
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.threads)
            )
    }


migrate_AtChat_Protocol_ChannelDataToEncrypt :
    Evergreen.V64.AtChat.Protocol.ChannelDataToEncrypt
    -> Evergreen.V65.AtChat.Protocol.ChannelDataToEncrypt
migrate_AtChat_Protocol_ChannelDataToEncrypt old =
    { channel =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k
                    , migrate_AtChat_Message_MessageContent migrate_AtChat_Id_Id migrate_AtChat_Id_Id w3_p1_v
                    )
                )
                (SeqDict.toList old.channel)
            )
    , threads =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k
                    , (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_MessageContent
                                        migrate_AtChat_Id_Id
                                        migrate_AtChat_Id_Id
                                        w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                      )
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.threads)
            )
    }


migrate_AtChat_RichText_Domain : Evergreen.V64.AtChat.RichText.Domain -> Evergreen.V65.AtChat.RichText.Domain
migrate_AtChat_RichText_Domain old =
    case old of
        Evergreen.V64.AtChat.RichText.Domain w3_x0 ->
            Evergreen.V65.AtChat.RichText.Domain w3_x0


migrate_AtChat_SetViewing_SetViewing :
    Evergreen.V64.AtChat.SetViewing.SetViewing
    -> Evergreen.V65.AtChat.SetViewing.SetViewing
migrate_AtChat_SetViewing_SetViewing old =
    case old of
        Evergreen.V64.AtChat.SetViewing.ViewDm w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.SetViewing.ViewDm
                (migrate_AtChat_UserSession_Viewing_DmData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_DmChannel_LoadedMessages w3_x1)

        Evergreen.V64.AtChat.SetViewing.ViewDmThread w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.SetViewing.ViewDmThread
                (migrate_AtChat_UserSession_Viewing_DmThreadData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message migrate_AtChat_Id_Id migrate_AtChat_Id_Id w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x1
                )

        Evergreen.V64.AtChat.SetViewing.ViewDiscordDm w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.SetViewing.ViewDiscordDm
                (migrate_AtChat_UserSession_Viewing_DiscordDmData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message identity identity w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x1
                )

        Evergreen.V64.AtChat.SetViewing.ViewChannel w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.SetViewing.ViewChannel
                (migrate_AtChat_UserSession_Viewing_ChannelData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_DmChannel_LoadedMessages w3_x1)

        Evergreen.V64.AtChat.SetViewing.ViewChannelThread w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.SetViewing.ViewChannelThread
                (migrate_AtChat_UserSession_Viewing_ChannelThreadData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message migrate_AtChat_Id_Id migrate_AtChat_Id_Id w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x1
                )

        Evergreen.V64.AtChat.SetViewing.ViewDiscordChannel w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.SetViewing.ViewDiscordChannel
                (migrate_AtChat_UserSession_Viewing_DiscordChannelData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_UserSession_ViewDiscordGuildData w3_x1)

        Evergreen.V64.AtChat.SetViewing.ViewDiscordChannelThread w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.SetViewing.ViewDiscordChannelThread
                (migrate_AtChat_UserSession_Viewing_DiscordChannelThreadData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_UserSession_ViewDiscordGuildData w3_x1)

        Evergreen.V64.AtChat.SetViewing.ViewSlackChannel w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.SetViewing.ViewSlackChannel
                (migrate_AtChat_UserSession_Viewing_SlackChannelData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message identity identity w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x1
                )

        Evergreen.V64.AtChat.SetViewing.ViewSlackDm w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.SetViewing.ViewSlackDm
                (migrate_AtChat_UserSession_Viewing_SlackDmData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message identity identity w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x1
                )

        Evergreen.V64.AtChat.SetViewing.ViewSlackChannelThread w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.SetViewing.ViewSlackChannelThread
                (migrate_AtChat_UserSession_Viewing_SlackChannelThreadData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message identity identity w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x1
                )

        Evergreen.V64.AtChat.SetViewing.ViewSlackDmThread w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.SetViewing.ViewSlackDmThread
                (migrate_AtChat_UserSession_Viewing_SlackDmThreadData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message identity identity w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x1
                )

        Evergreen.V64.AtChat.SetViewing.StopViewingChannel ->
            Evergreen.V65.AtChat.SetViewing.StopViewingChannel

        Evergreen.V64.AtChat.SetViewing.ViewOverview w3_x0 ->
            Evergreen.V65.AtChat.SetViewing.ViewOverview
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_UserSession_UnreadOverviewData w3_x0)


migrate_AtChat_TextEditor_LocalChange :
    Evergreen.V59.AtChat.TextEditor.LocalChange
    -> Evergreen.V65.AtChat.TextEditor.LocalChange
migrate_AtChat_TextEditor_LocalChange old =
    case old of
        Evergreen.V59.AtChat.TextEditor.Local_EditChange w3_x0 ->
            Evergreen.V65.AtChat.TextEditor.Local_EditChange (migrate_AtChat_TextEditor_EditChange w3_x0)

        Evergreen.V59.AtChat.TextEditor.Local_Reset ->
            Evergreen.V65.AtChat.TextEditor.Local_Reset

        Evergreen.V59.AtChat.TextEditor.Local_Undo ->
            Evergreen.V65.AtChat.TextEditor.Local_Undo

        Evergreen.V59.AtChat.TextEditor.Local_Redo ->
            Evergreen.V65.AtChat.TextEditor.Local_Redo


migrate_AtChat_User_DeletedMessageVisibility :
    Evergreen.V64.AtChat.User.DeletedMessageVisibility
    -> Evergreen.V65.AtChat.User.DeletedMessageVisibility
migrate_AtChat_User_DeletedMessageVisibility old =
    case old of
        Evergreen.V64.AtChat.User.ShowDeletedMessages ->
            Evergreen.V65.AtChat.User.ShowDeletedMessages

        Evergreen.V64.AtChat.User.HideDeletedMessages ->
            Evergreen.V65.AtChat.User.HideDeletedMessages


migrate_AtChat_User_EmailNotifications :
    Evergreen.V64.AtChat.User.EmailNotifications
    -> Evergreen.V65.AtChat.User.EmailNotifications
migrate_AtChat_User_EmailNotifications old =
    case old of
        Evergreen.V64.AtChat.User.NeverNotifyMe ->
            Evergreen.V65.AtChat.User.NeverNotifyMe

        Evergreen.V64.AtChat.User.NotifyMeWhenMentioned ->
            Evergreen.V65.AtChat.User.NotifyMeWhenMentioned


migrate_AtChat_User_EmbedVisibility :
    Evergreen.V64.AtChat.User.EmbedVisibility
    -> Evergreen.V65.AtChat.User.EmbedVisibility
migrate_AtChat_User_EmbedVisibility old =
    case old of
        Evergreen.V64.AtChat.User.ShowEmbeds ->
            Evergreen.V65.AtChat.User.ShowEmbeds

        Evergreen.V64.AtChat.User.HideEmbeds ->
            Evergreen.V65.AtChat.User.HideEmbeds


migrate_AtChat_User_NotificationLevel :
    Evergreen.V64.AtChat.User.NotificationLevel
    -> Evergreen.V65.AtChat.User.NotificationLevel
migrate_AtChat_User_NotificationLevel old =
    case old of
        Evergreen.V64.AtChat.User.NotifyOnEveryMessage ->
            Evergreen.V65.AtChat.User.NotifyOnEveryMessage

        Evergreen.V64.AtChat.User.NotifyOnMention ->
            Evergreen.V65.AtChat.User.NotifyOnMention


migrate_AtChat_UserSession_SheepGameQuestion :
    Evergreen.V64.AtChat.UserSession.SheepGameQuestion
    -> Evergreen.V65.AtChat.UserSession.SheepGameQuestion
migrate_AtChat_UserSession_SheepGameQuestion old =
    { text = old.text
    , attachedFiles =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                (SeqDict.toList old.attachedFiles)
            )
    }


migrate_AtChat_UserSession_ToBeFilledInByBackend :
    (old_a -> new_a)
    -> Evergreen.V64.AtChat.UserSession.ToBeFilledInByBackend old_a
    -> Evergreen.V65.AtChat.UserSession.ToBeFilledInByBackend new_a
migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_a old =
    case old of
        Evergreen.V64.AtChat.UserSession.EmptyPlaceholder ->
            Evergreen.V65.AtChat.UserSession.EmptyPlaceholder

        Evergreen.V64.AtChat.UserSession.FilledInByBackend w3_x0 ->
            Evergreen.V65.AtChat.UserSession.FilledInByBackend (migrate_a w3_x0)


migrate_AtChat_UserSession_UserOptionSection :
    Evergreen.V64.AtChat.UserSession.UserOptionSection
    -> Evergreen.V65.AtChat.UserSession.UserOptionSection
migrate_AtChat_UserSession_UserOptionSection old =
    case old of
        Evergreen.V64.AtChat.UserSession.UserOption_TwoFactorAuthentication ->
            Evergreen.V65.AtChat.UserSession.UserOption_TwoFactorAuthentication

        Evergreen.V64.AtChat.UserSession.UserOption_Settings ->
            Evergreen.V65.AtChat.UserSession.UserOption_Settings

        Evergreen.V64.AtChat.UserSession.UserOption_WhitelistedDomains ->
            Evergreen.V65.AtChat.UserSession.UserOption_WhitelistedDomains

        Evergreen.V64.AtChat.UserSession.UserOption_E2ee ->
            Evergreen.V65.AtChat.UserSession.UserOption_E2ee

        Evergreen.V64.AtChat.UserSession.UserOption_Discord ->
            Evergreen.V65.AtChat.UserSession.UserOption_Discord

        Evergreen.V64.AtChat.UserSession.UserOption_ConnectedDevices ->
            Evergreen.V65.AtChat.UserSession.UserOption_ConnectedDevices

        Evergreen.V64.AtChat.UserSession.UserOption_Debug ->
            Evergreen.V65.AtChat.UserSession.UserOption_Debug

        Evergreen.V64.AtChat.UserSession.UserOption_Privacy ->
            Evergreen.V65.AtChat.UserSession.UserOption_Privacy

        Evergreen.V64.AtChat.UserSession.UserOption_Slack ->
            Evergreen.V65.AtChat.UserSession.UserOption_Slack

        Evergreen.V64.AtChat.UserSession.UserOption_GuildOrder ->
            Evergreen.V65.AtChat.UserSession.UserOption_GuildOrder


migrate_AtChat_VisibleMessages_PageRequest :
    Evergreen.V59.AtChat.VisibleMessages.PageRequest old_messageId
    -> Evergreen.V65.AtChat.VisibleMessages.PageRequest new_messageId
migrate_AtChat_VisibleMessages_PageRequest old =
    case old of
        Evergreen.V59.AtChat.VisibleMessages.PageBefore w3_x0 ->
            Evergreen.V65.AtChat.VisibleMessages.PageBefore (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V59.AtChat.VisibleMessages.PageFrom w3_x0 ->
            Evergreen.V65.AtChat.VisibleMessages.PageFrom (migrate_AtChat_Id_Id w3_x0)


migrate_AtChat_Call_ServerChange : Evergreen.V59.AtChat.Call.ServerChange -> Evergreen.V65.AtChat.Call.ServerChange
migrate_AtChat_Call_ServerChange old =
    case old of
        Evergreen.V59.AtChat.Call.Server_YouJoined w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Call.Server_YouJoined w3_x0 (migrate_AtChat_Call_CallId w3_x1)

        Evergreen.V59.AtChat.Call.Server_OtherJoined w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Call.Server_OtherJoined
                w3_x0
                (migrate_AtChat_Call_ConnectionId w3_x1)
                (migrate_AtChat_Call_RemoteCallData w3_x2)

        Evergreen.V59.AtChat.Call.Server_Left w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Call.Server_Left w3_x0 (migrate_AtChat_Call_ConnectionId w3_x1)

        Evergreen.V59.AtChat.Call.Server_SetRemoteCallData w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Call.Server_SetRemoteCallData
                (migrate_AtChat_Call_ConnectionId w3_x0)
                (migrate_AtChat_Call_RemoteCallData w3_x1)

        Evergreen.V59.AtChat.Call.Server_RecordingChanged w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Call.Server_RecordingChanged
                (migrate_AtChat_Call_CallId w3_x0)
                (Maybe.map migrate_AtChat_Call_RecordingStatus w3_x1)


migrate_AtChat_LinkedAndOtherDiscordUsers_DiscordFrontendCurrentUser :
    Evergreen.V64.AtChat.LinkedAndOtherDiscordUsers.DiscordFrontendCurrentUser
    -> Evergreen.V65.AtChat.LinkedAndOtherDiscordUsers.DiscordFrontendCurrentUser
migrate_AtChat_LinkedAndOtherDiscordUsers_DiscordFrontendCurrentUser old =
    { name = old.name
    , color = old.color
    , icon = old.icon
    , email = old.email
    , needsAuthAgain = old.needsAuthAgain
    , linkedAt = old.linkedAt
    , isLoadingData = old.isLoadingData
    }


migrate_AtChat_LocalState_LastBackup :
    Evergreen.V64.AtChat.LocalState.LastBackup
    -> Evergreen.V65.AtChat.LocalState.LastBackup
migrate_AtChat_LocalState_LastBackup old =
    { createdAt = old.createdAt
    , contents = migrate_AtChat_LocalState_BackupContents old.contents
    }


migrate_AtChat_LocalState_LoadingDiscordChannel :
    (old_messages -> new_messages)
    -> Evergreen.V64.AtChat.LocalState.LoadingDiscordChannel old_messages
    -> Evergreen.V65.AtChat.LocalState.LoadingDiscordChannel new_messages
migrate_AtChat_LocalState_LoadingDiscordChannel migrate_messages old =
    case old of
        Evergreen.V64.AtChat.LocalState.LoadingDiscordDmChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.LocalState.LoadingDiscordDmChannel
                w3_x0
                w3_x1
                (migrate_AtChat_LocalState_LoadingDiscordChannelStep migrate_messages w3_x2)

        Evergreen.V64.AtChat.LocalState.LoadingDiscordGuildChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.LocalState.LoadingDiscordGuildChannel
                w3_x0
                w3_x1
                w3_x2
                (migrate_AtChat_LocalState_LoadingDiscordChannelStep migrate_messages w3_x3)


migrate_AtChat_Log_Log : Evergreen.V59.AtChat.Log.Log -> Evergreen.V65.AtChat.Log.Log
migrate_AtChat_Log_Log old =
    case old of
        Evergreen.V59.AtChat.Log.LoginEmail w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Log.LoginEmail w3_x0 w3_x1

        Evergreen.V59.AtChat.Log.FailedToSendNotificationEmail w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Log.FailedToSendNotificationEmail w3_x0 w3_x1

        Evergreen.V59.AtChat.Log.LoginsRateLimited w3_x0 ->
            Evergreen.V65.AtChat.Log.LoginsRateLimited (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V59.AtChat.Log.ChangedUsers w3_x0 ->
            Evergreen.V65.AtChat.Log.ChangedUsers (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V59.AtChat.Log.SendLogErrorEmailFailed w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Log.SendLogErrorEmailFailed w3_x0 w3_x1

        Evergreen.V59.AtChat.Log.PushNotificationError w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Log.PushNotificationError (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V59.AtChat.Log.FailedToDeleteDiscordGuildMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V65.AtChat.Log.FailedToDeleteDiscordGuildMessage
                w3_x0
                w3_x1
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x2)
                w3_x3
                w3_x4

        Evergreen.V59.AtChat.Log.FailedToDeleteDiscordDmMessage w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Log.FailedToDeleteDiscordDmMessage w3_x0 (migrate_AtChat_Id_Id w3_x1) w3_x2 w3_x3

        Evergreen.V59.AtChat.Log.FailedToEditDiscordGuildMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V65.AtChat.Log.FailedToEditDiscordGuildMessage
                w3_x0
                w3_x1
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x2)
                w3_x3
                w3_x4

        Evergreen.V59.AtChat.Log.FailedToEditDiscordDmMessage w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Log.FailedToEditDiscordDmMessage w3_x0 (migrate_AtChat_Id_Id w3_x1) w3_x2 w3_x3

        Evergreen.V59.AtChat.Log.FailedToAddReactionToDiscordGuildMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V65.AtChat.Log.FailedToAddReactionToDiscordGuildMessage
                w3_x0
                w3_x1
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x2)
                w3_x3
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x4)
                w3_x5

        Evergreen.V59.AtChat.Log.FailedToAddReactionToDiscordDmMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V65.AtChat.Log.FailedToAddReactionToDiscordDmMessage
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                w3_x2
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x3)
                w3_x4

        Evergreen.V59.AtChat.Log.FailedToRemoveReactionToDiscordGuildMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V65.AtChat.Log.FailedToRemoveReactionToDiscordGuildMessage
                w3_x0
                w3_x1
                (migrate_AtChat_Id_ThreadRouteWithMessage w3_x2)
                w3_x3
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x4)
                w3_x5

        Evergreen.V59.AtChat.Log.FailedToRemoveReactionToDiscordDmMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V65.AtChat.Log.FailedToRemoveReactionToDiscordDmMessage
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                w3_x2
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x3)
                w3_x4

        Evergreen.V59.AtChat.Log.FailedToLoadDiscordUserData w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Log.FailedToLoadDiscordUserData w3_x0 w3_x1

        Evergreen.V59.AtChat.Log.FailedToSendDiscordGuildMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V65.AtChat.Log.FailedToSendDiscordGuildMessage
                w3_x0
                w3_x1
                w3_x2
                (migrate_AtChat_Id_ThreadRouteWithMaybeMessage w3_x3)
                w3_x4

        Evergreen.V59.AtChat.Log.FailedToSendDiscordDmMessage w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Log.FailedToSendDiscordDmMessage w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Log.FailedToGetDiscordUserAvatars w3_x0 ->
            Evergreen.V65.AtChat.Log.FailedToGetDiscordUserAvatars w3_x0

        Evergreen.V59.AtChat.Log.FailedToParseDiscordWebsocket w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Log.FailedToParseDiscordWebsocket w3_x0 w3_x1

        Evergreen.V59.AtChat.Log.FailedToGetDataForJoinedOrCreatedDiscordGuild w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Log.FailedToGetDataForJoinedOrCreatedDiscordGuild w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Log.FailedToReloadDiscordGuild w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Log.FailedToReloadDiscordGuild w3_x0 w3_x1

        Evergreen.V59.AtChat.Log.EmptyDiscordMessage w3_x0 ->
            Evergreen.V65.AtChat.Log.EmptyDiscordMessage w3_x0

        Evergreen.V59.AtChat.Log.FailedToLoadDiscordGuildStickers w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Log.FailedToLoadDiscordGuildStickers
                (migrate_Nonempty_Nonempty (\( w3_t2_0, w3_t2_1 ) -> ( migrate_AtChat_Id_Id w3_t2_0, w3_t2_1 )) w3_x0)
                w3_x1

        Evergreen.V59.AtChat.Log.FailedToLoadDiscordStandardStickerPacks w3_x0 ->
            Evergreen.V65.AtChat.Log.FailedToLoadDiscordStandardStickerPacks w3_x0

        Evergreen.V59.AtChat.Log.FailedToLoadDiscordGuildCustomEmojis w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Log.FailedToLoadDiscordGuildCustomEmojis
                (migrate_Nonempty_Nonempty (\( w3_t2_0, w3_t2_1 ) -> ( migrate_AtChat_Id_Id w3_t2_0, w3_t2_1 )) w3_x0)
                w3_x1

        Evergreen.V59.AtChat.Log.FailedToGenerateScheduledBackup w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Log.FailedToGenerateScheduledBackup w3_x0 w3_x1

        Evergreen.V59.AtChat.Log.FailedToRegenerateServerSecret w3_x0 ->
            Evergreen.V65.AtChat.Log.FailedToRegenerateServerSecret w3_x0

        Evergreen.V59.AtChat.Log.FailedToDeleteOrphanedFiles w3_x0 ->
            Evergreen.V65.AtChat.Log.FailedToDeleteOrphanedFiles w3_x0

        Evergreen.V59.AtChat.Log.FailedToLoadSlackConversations w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Log.FailedToLoadSlackConversations w3_x0 w3_x1

        Evergreen.V59.AtChat.Log.FailedToLoadSlackCustomEmojis w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Log.FailedToLoadSlackCustomEmojis
                w3_x0
                (migrate_Nonempty_Nonempty (\( w3_t2_0, w3_t2_1 ) -> ( migrate_AtChat_Id_Id w3_t2_0, w3_t2_1 )) w3_x1)
                w3_x2

        Evergreen.V59.AtChat.Log.FailedToSendSlackMessage w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Log.FailedToSendSlackMessage (migrate_AtChat_Id_SlackGuildOrDmId w3_x0) w3_x1

        Evergreen.V59.AtChat.Log.FailedToChangeSlackReaction w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Log.FailedToChangeSlackReaction (migrate_AtChat_Id_SlackGuildOrDmId w3_x0) w3_x1

        Evergreen.V59.AtChat.Log.FailedToDeleteSlackMessage w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Log.FailedToDeleteSlackMessage (migrate_AtChat_Id_SlackGuildOrDmId w3_x0) w3_x1

        Evergreen.V59.AtChat.Log.FailedToEditSlackMessage w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Log.FailedToEditSlackMessage (migrate_AtChat_Id_SlackGuildOrDmId w3_x0) w3_x1

        Evergreen.V59.AtChat.Log.ReceivedTypeThatIsAlwaysInvalid ->
            Evergreen.V65.AtChat.Log.ReceivedTypeThatIsAlwaysInvalid

        Evergreen.V59.AtChat.Log.DeletedLog ->
            Evergreen.V65.AtChat.Log.DeletedLog


migrate_AtChat_Message_CallRecordingFile :
    (old_userId -> new_userId)
    -> Evergreen.V64.AtChat.Message.CallRecordingFile old_userId
    -> Evergreen.V65.AtChat.Message.CallRecordingFile new_userId
migrate_AtChat_Message_CallRecordingFile migrate_userId old =
    { recordedBy = migrate_userId old.recordedBy
    , name = old.name
    , startedAt = old.startedAt
    , endedAt = old.endedAt
    , size = old.size
    , uploaded = old.uploaded
    }


migrate_AtChat_Message_CallRecordingZip :
    Evergreen.V64.AtChat.Message.CallRecordingZip
    -> Evergreen.V65.AtChat.Message.CallRecordingZip
migrate_AtChat_Message_CallRecordingZip old =
    { fileHash = old.fileHash
    , size = old.size
    , fileCount = old.fileCount
    }


migrate_AtChat_Message_ChangeAttachments :
    Evergreen.V64.AtChat.Message.ChangeAttachments
    -> Evergreen.V65.AtChat.Message.ChangeAttachments
migrate_AtChat_Message_ChangeAttachments old =
    case old of
        Evergreen.V64.AtChat.Message.ChangeAttachments w3_x0 ->
            Evergreen.V65.AtChat.Message.ChangeAttachments
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x0)
                    )
                )

        Evergreen.V64.AtChat.Message.DoNotChangeAttachments ->
            Evergreen.V65.AtChat.Message.DoNotChangeAttachments


migrate_AtChat_Pages_Admin_InitAdminData :
    Evergreen.V64.AtChat.Pages.Admin.InitAdminData
    -> Evergreen.V65.AtChat.Pages.Admin.InitAdminData
migrate_AtChat_Pages_Admin_InitAdminData old =
    { emailNotificationsEnabled = old.emailNotificationsEnabled
    , twoFactorAuthentication =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                (SeqDict.toList old.twoFactorAuthentication)
            )
    , privateVapidKey = migrate_AtChat_LocalState_PrivateVapidKey old.privateVapidKey
    , openRouterKey = old.openRouterKey
    , notifyAdminsToken = old.notifyAdminsToken
    , notifyAdminsBotUserId = Maybe.map migrate_AtChat_Id_Id old.notifyAdminsBotUserId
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
    Evergreen.V64.AtChat.Protocol.RepliedToData
    -> Evergreen.V65.AtChat.Protocol.RepliedToData
migrate_AtChat_Protocol_RepliedToData old =
    case old of
        Evergreen.V64.AtChat.Protocol.NoReplyData ->
            Evergreen.V65.AtChat.Protocol.NoReplyData

        Evergreen.V64.AtChat.Protocol.RepliedToMessage w3_x0 ->
            Evergreen.V65.AtChat.Protocol.RepliedToMessage
                (migrate_AtChat_Message_Message migrate_AtChat_Id_Id migrate_AtChat_Id_Id w3_x0)

        Evergreen.V64.AtChat.Protocol.RepliedToThreadMessage w3_x0 ->
            Evergreen.V65.AtChat.Protocol.RepliedToThreadMessage
                (migrate_AtChat_Message_Message migrate_AtChat_Id_Id migrate_AtChat_Id_Id w3_x0)

        Evergreen.V64.AtChat.Protocol.RepliedToGame w3_x0 ->
            Evergreen.V65.AtChat.Protocol.RepliedToGame (migrate_AtChat_Game_LoadedMatch w3_x0)


migrate_AtChat_TextEditor_ServerChange :
    Evergreen.V59.AtChat.TextEditor.ServerChange
    -> Evergreen.V65.AtChat.TextEditor.ServerChange
migrate_AtChat_TextEditor_ServerChange old =
    case old of
        Evergreen.V59.AtChat.TextEditor.Server_EditChange w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.TextEditor.Server_EditChange
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_TextEditor_EditChange w3_x1)

        Evergreen.V59.AtChat.TextEditor.Server_Reset ->
            Evergreen.V65.AtChat.TextEditor.Server_Reset

        Evergreen.V59.AtChat.TextEditor.Server_Undo w3_x0 ->
            Evergreen.V65.AtChat.TextEditor.Server_Undo (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V59.AtChat.TextEditor.Server_Redo w3_x0 ->
            Evergreen.V65.AtChat.TextEditor.Server_Redo (migrate_AtChat_Id_Id w3_x0)


migrate_AtChat_UserSession_DiscordFrontendUser :
    Evergreen.V64.AtChat.UserSession.DiscordFrontendUser
    -> Evergreen.V65.AtChat.UserSession.DiscordFrontendUser
migrate_AtChat_UserSession_DiscordFrontendUser old =
    { name = old.name
    , icon = old.icon
    , color = old.color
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


migrate_AtChat_Drawing_Stroke : Evergreen.V64.AtChat.Drawing.Stroke -> Evergreen.V65.AtChat.Drawing.Stroke
migrate_AtChat_Drawing_Stroke old =
    { points = old.points
    }


migrate_AtChat_MessageArray_Run :
    (old_userId -> new_userId)
    -> (old_channelId -> new_channelId)
    -> Evergreen.V64.AtChat.MessageArray.Run old_messageId old_userId old_channelId
    -> Evergreen.V65.AtChat.MessageArray.Run new_messageId new_userId new_channelId
migrate_AtChat_MessageArray_Run migrate_userId migrate_channelId old =
    { start = old.start
    , values = Array.map (migrate_AtChat_Message_Message migrate_userId migrate_channelId) old.values
    }


migrate_AtChat_DmChannel_E2eeEnabledData :
    Evergreen.V64.AtChat.DmChannel.E2eeEnabledData
    -> Evergreen.V65.AtChat.DmChannel.E2eeEnabledData
migrate_AtChat_DmChannel_E2eeEnabledData old =
    { enabledAt = old.enabledAt
    , requestedBy = (\( w3_t1_0, w3_t1_1 ) -> ( migrate_AtChat_Id_Id w3_t1_0, w3_t1_1 )) old.requestedBy
    }


migrate_AtChat_Game_FrontendGameData :
    Evergreen.V64.AtChat.Game.FrontendGameData
    -> Evergreen.V65.AtChat.Game.FrontendGameData
migrate_AtChat_Game_FrontendGameData old =
    case old of
        Evergreen.V64.AtChat.Game.FrontendGameData_Go w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Game.FrontendGameData_Go
                (migrate_AtChat_Go_ValidatedSetup w3_x0)
                (Array.map migrate_AtChat_Go_ActionWithTime w3_x1)
                (migrate_AtChat_Go_Shared w3_x2)

        Evergreen.V64.AtChat.Game.FrontendGameData_WordSpellingGame w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Game.FrontendGameData_WordSpellingGame
                (migrate_AtChat_WordSpellingGame_ValidatedSetup w3_x0)
                (Array.map migrate_AtChat_WordSpellingGame_ActionWithTime w3_x1)
                (migrate_AtChat_WordSpellingGame_Shared w3_x2)

        Evergreen.V64.AtChat.Game.FrontendGameData_SheepGame w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Game.FrontendGameData_SheepGame
                (migrate_AtChat_SheepGame_ValidatedSetup w3_x0)
                (Array.map migrate_AtChat_SheepGame_ActionWithTime w3_x1)
                (migrate_AtChat_SheepGame_Shared w3_x2)


migrate_AtChat_Message_GameType : Evergreen.V64.AtChat.Message.GameType -> Evergreen.V65.AtChat.Message.GameType
migrate_AtChat_Message_GameType old =
    case old of
        Evergreen.V64.AtChat.Message.GameType_Go ->
            Evergreen.V65.AtChat.Message.GameType_Go

        Evergreen.V64.AtChat.Message.GameType_WordSpellingGame ->
            Evergreen.V65.AtChat.Message.GameType_WordSpellingGame

        Evergreen.V64.AtChat.Message.GameType_SheepGame ->
            Evergreen.V65.AtChat.Message.GameType_SheepGame


migrate_AtChat_DmChannelId_DmChannelId :
    Evergreen.V59.AtChat.DmChannelId.DmChannelId
    -> Evergreen.V65.AtChat.DmChannelId.DmChannelId
migrate_AtChat_DmChannelId_DmChannelId old =
    case old of
        Evergreen.V59.AtChat.DmChannelId.DmChannelId w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.DmChannelId.DmChannelId (migrate_AtChat_Id_Id w3_x0) (migrate_AtChat_Id_Id w3_x1)


migrate_AtChat_LocalState_AdminDataStatus :
    (old_a -> new_a)
    -> Evergreen.V64.AtChat.LocalState.AdminDataStatus old_a
    -> Evergreen.V65.AtChat.LocalState.AdminDataStatus new_a
migrate_AtChat_LocalState_AdminDataStatus migrate_a old =
    case old of
        Evergreen.V64.AtChat.LocalState.AdminDataNotLoaded ->
            Evergreen.V65.AtChat.LocalState.AdminDataNotLoaded

        Evergreen.V64.AtChat.LocalState.AdminDataLoading ->
            Evergreen.V65.AtChat.LocalState.AdminDataLoading

        Evergreen.V64.AtChat.LocalState.AdminDataLoaded w3_x0 ->
            Evergreen.V65.AtChat.LocalState.AdminDataLoaded (migrate_a w3_x0)


migrate_AtChat_LocalState_AdminData_DeletedGuild :
    Evergreen.V64.AtChat.LocalState.AdminData_DeletedGuild
    -> Evergreen.V65.AtChat.LocalState.AdminData_DeletedGuild
migrate_AtChat_LocalState_AdminData_DeletedGuild old =
    { name = old.name
    , owner = migrate_AtChat_Id_Id old.owner
    , memberCount = old.memberCount
    , deletedAt = old.deletedAt
    }


migrate_AtChat_LocalState_AdminData_DiscordDmChannel :
    Evergreen.V64.AtChat.LocalState.AdminData_DiscordDmChannel
    -> Evergreen.V65.AtChat.LocalState.AdminData_DiscordDmChannel
migrate_AtChat_LocalState_AdminData_DiscordDmChannel old =
    { members = old.members
    , messageCount = old.messageCount
    , firstMessage = Maybe.map (migrate_AtChat_Message_Message identity identity) old.firstMessage
    }


migrate_AtChat_LocalState_AdminData_DiscordGuild :
    Evergreen.V64.AtChat.LocalState.AdminData_DiscordGuild
    -> Evergreen.V65.AtChat.LocalState.AdminData_DiscordGuild
migrate_AtChat_LocalState_AdminData_DiscordGuild old =
    { name = old.name
    , channels = SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DiscordChannel) old.channels
    , membersAndOwner = old.membersAndOwner
    , roles = SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordRole) old.roles
    }


migrate_AtChat_LocalState_AdminData_DmChannel :
    Evergreen.V64.AtChat.LocalState.AdminData_DmChannel
    -> Evergreen.V65.AtChat.LocalState.AdminData_DmChannel
migrate_AtChat_LocalState_AdminData_DmChannel old =
    { messageCount = old.messageCount
    , threadCount = old.threadCount
    }


migrate_AtChat_LocalState_AdminData_Guild :
    Evergreen.V64.AtChat.LocalState.AdminData_Guild
    -> Evergreen.V65.AtChat.LocalState.AdminData_Guild
migrate_AtChat_LocalState_AdminData_Guild old =
    { name = old.name
    , channels =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_LocalState_AdminData_GuildChannel w3_p1_v )
                )
                (SeqDict.toList old.channels)
            )
    , memberCount = old.memberCount
    , owner = migrate_AtChat_Id_Id old.owner
    }


migrate_AtChat_LocalState_AdminData_SlackDmChannel :
    Evergreen.V64.AtChat.LocalState.AdminData_SlackDmChannel
    -> Evergreen.V65.AtChat.LocalState.AdminData_SlackDmChannel
migrate_AtChat_LocalState_AdminData_SlackDmChannel old =
    { teamId = old.teamId
    , members = old.members
    , messageCount = old.messageCount
    , firstMessage = Maybe.map (migrate_AtChat_Message_Message identity identity) old.firstMessage
    }


migrate_AtChat_LocalState_AdminData_SlackWorkspace :
    Evergreen.V64.AtChat.LocalState.AdminData_SlackWorkspace
    -> Evergreen.V65.AtChat.LocalState.AdminData_SlackWorkspace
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
    , linkedUsers =
        SeqDict.map
            (\_ -> \w3_r2 -> { name = w3_r2.name, linkedTo = migrate_AtChat_Id_Id w3_r2.linkedTo })
            old.linkedUsers
    , userCount = old.userCount
    }


migrate_AtChat_LocalState_ConnectionData :
    Evergreen.V64.AtChat.LocalState.ConnectionData
    -> Evergreen.V65.AtChat.LocalState.ConnectionData
migrate_AtChat_LocalState_ConnectionData old =
    { lastRequest = migrate_AtChat_LocalState_LastRequest old.lastRequest
    , call = migrate_AtChat_LocalState_CallStatus old.call
    , remoteCallData = migrate_AtChat_Call_RemoteCallData old.remoteCallData
    , currentlyViewing = migrate_AtChat_UserSession_Viewing old.currentlyViewing
    , peerToPeerFiles = SeqDict.map (\_ -> migrate_AtChat_PeerToPeer_SharedFile) old.peerToPeerFiles
    }


migrate_AtChat_LocalState_DeleteOrphanedFilesStatus :
    Evergreen.V64.AtChat.LocalState.DeleteOrphanedFilesStatus
    -> Evergreen.V65.AtChat.LocalState.DeleteOrphanedFilesStatus
migrate_AtChat_LocalState_DeleteOrphanedFilesStatus old =
    case old of
        Evergreen.V64.AtChat.LocalState.NotDeletingOrphanedFiles ->
            Evergreen.V65.AtChat.LocalState.NotDeletingOrphanedFiles

        Evergreen.V64.AtChat.LocalState.DeletingOrphanedFiles ->
            Evergreen.V65.AtChat.LocalState.DeletingOrphanedFiles

        Evergreen.V64.AtChat.LocalState.DeletingOrphanedFilesFailed w3_x0 ->
            Evergreen.V65.AtChat.LocalState.DeletingOrphanedFilesFailed w3_x0


migrate_AtChat_LocalState_DiscordUserData_ForAdmin :
    Evergreen.V64.AtChat.LocalState.DiscordUserData_ForAdmin
    -> Evergreen.V65.AtChat.LocalState.DiscordUserData_ForAdmin
migrate_AtChat_LocalState_DiscordUserData_ForAdmin old =
    case old of
        Evergreen.V64.AtChat.LocalState.BasicData_ForAdmin w3_x0 ->
            Evergreen.V65.AtChat.LocalState.BasicData_ForAdmin w3_x0

        Evergreen.V64.AtChat.LocalState.FullData_ForAdmin w3_x0 ->
            Evergreen.V65.AtChat.LocalState.FullData_ForAdmin
                ((\w3_r1 ->
                    { user = w3_r1.user
                    , linkedTo = migrate_AtChat_Id_Id w3_r1.linkedTo
                    , icon = w3_r1.icon
                    , linkedAt = w3_r1.linkedAt
                    , isLoadingData = w3_r1.isLoadingData
                    , gateway = migrate_AtChat_LocalState_DiscordGatewayStatus w3_r1.gateway
                    }
                 )
                    w3_x0
                )

        Evergreen.V64.AtChat.LocalState.NeedsAuthAgain_ForAdmin w3_x0 ->
            Evergreen.V65.AtChat.LocalState.NeedsAuthAgain_ForAdmin
                ((\w3_r1 ->
                    { user = w3_r1.user
                    , linkedTo = migrate_AtChat_Id_Id w3_r1.linkedTo
                    , icon = w3_r1.icon
                    , linkedAt = w3_r1.linkedAt
                    }
                 )
                    w3_x0
                )


migrate_AtChat_LocalState_LogWithTime :
    Evergreen.V64.AtChat.LocalState.LogWithTime
    -> Evergreen.V65.AtChat.LocalState.LogWithTime
migrate_AtChat_LocalState_LogWithTime old =
    { time = old.time
    , log = migrate_AtChat_Log_Log old.log
    }


migrate_AtChat_LocalState_PrivateVapidKey :
    Evergreen.V64.AtChat.LocalState.PrivateVapidKey
    -> Evergreen.V65.AtChat.LocalState.PrivateVapidKey
migrate_AtChat_LocalState_PrivateVapidKey old =
    case old of
        Evergreen.V64.AtChat.LocalState.PrivateVapidKey w3_x0 ->
            Evergreen.V65.AtChat.LocalState.PrivateVapidKey w3_x0


migrate_AtChat_LocalState_ServerSecretStatus :
    Evergreen.V64.AtChat.LocalState.ServerSecretStatus
    -> Evergreen.V65.AtChat.LocalState.ServerSecretStatus
migrate_AtChat_LocalState_ServerSecretStatus old =
    case old of
        Evergreen.V64.AtChat.LocalState.NotBeingRegenerated w3_x0 ->
            Evergreen.V65.AtChat.LocalState.NotBeingRegenerated w3_x0

        Evergreen.V64.AtChat.LocalState.BeingRegenerated ->
            Evergreen.V65.AtChat.LocalState.BeingRegenerated

        Evergreen.V64.AtChat.LocalState.RegenerationFailed w3_x0 ->
            Evergreen.V65.AtChat.LocalState.RegenerationFailed w3_x0


migrate_AtChat_LocalState_WebsocketClosedEvent :
    Evergreen.V64.AtChat.LocalState.WebsocketClosedEvent
    -> Evergreen.V65.AtChat.LocalState.WebsocketClosedEvent
migrate_AtChat_LocalState_WebsocketClosedEvent old =
    case old of
        Evergreen.V64.AtChat.LocalState.WebsocketClosed_CloseAndReopenForUser w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.LocalState.WebsocketClosed_CloseAndReopenForUser w3_x0 w3_x1

        Evergreen.V64.AtChat.LocalState.WebsocketClosed_UnlinkDiscordUser w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.LocalState.WebsocketClosed_UnlinkDiscordUser w3_x0 w3_x1

        Evergreen.V64.AtChat.LocalState.WebsocketClosed_ClosedByBackendForUser w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.LocalState.WebsocketClosed_ClosedByBackendForUser w3_x0 w3_x1

        Evergreen.V64.AtChat.LocalState.WebsocketClosed_ListenCloseEvent w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.LocalState.WebsocketClosed_ListenCloseEvent w3_x0 w3_x1 w3_x2 w3_x3


migrate_AtChat_LocalState_WordSpellingGameStatus :
    Evergreen.V64.AtChat.LocalState.WordSpellingGameStatus
    -> Evergreen.V65.AtChat.LocalState.WordSpellingGameStatus
migrate_AtChat_LocalState_WordSpellingGameStatus old =
    case old of
        Evergreen.V64.AtChat.LocalState.WordSpellingGameStatus_NotLoaded ->
            Evergreen.V65.AtChat.LocalState.WordSpellingGameStatus_NotLoaded

        Evergreen.V64.AtChat.LocalState.WordSpellingGameStatus_Loading ->
            Evergreen.V65.AtChat.LocalState.WordSpellingGameStatus_Loading

        Evergreen.V64.AtChat.LocalState.WordSpellingGameStatus_Error w3_x0 ->
            Evergreen.V65.AtChat.LocalState.WordSpellingGameStatus_Error w3_x0

        Evergreen.V64.AtChat.LocalState.WordSpellingGameStatus_Loaded ->
            Evergreen.V65.AtChat.LocalState.WordSpellingGameStatus_Loaded


migrate_AtChat_Pagination_Pagination :
    (old_a -> new_a)
    -> Evergreen.V59.AtChat.Pagination.Pagination old_a
    -> Evergreen.V65.AtChat.Pagination.Pagination new_a
migrate_AtChat_Pagination_Pagination migrate_a old =
    { pages =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_Pagination_PageStatus migrate_a w3_p1_v )
                )
                (SeqDict.toList old.pages)
            )
    , currentPage = migrate_AtChat_Id_Id old.currentPage
    , previousPage = migrate_AtChat_Id_Id old.previousPage
    , totalItems = old.totalItems
    }


migrate_AtChat_ToBackendLog_ToBackendLogData :
    Evergreen.V59.AtChat.ToBackendLog.ToBackendLogData
    -> Evergreen.V65.AtChat.ToBackendLog.ToBackendLogData
migrate_AtChat_ToBackendLog_ToBackendLogData old =
    { toBackendLog = migrate_AtChat_ToBackendLog_ToBackendLog old.toBackendLog
    , userId = Maybe.map migrate_AtChat_Id_Id old.userId
    , startTime = old.startTime
    , endTime = old.endTime
    }


migrate_AtChat_User_BackendUser : Evergreen.V64.AtChat.User.BackendUser -> Evergreen.V65.AtChat.User.BackendUser
migrate_AtChat_User_BackendUser old =
    { name = old.name
    , color = old.color
    , isAdmin = old.isAdmin
    , email = migrate_AtChat_User_BackendUserStatus old.email
    , recentLoginEmails = old.recentLoginEmails
    , lastLogPageViewed = migrate_AtChat_Id_Id old.lastLogPageViewed
    , createdAt = old.createdAt
    , emailNotifications = migrate_AtChat_User_EmailNotifications old.emailNotifications
    , embedVisibility = migrate_AtChat_User_EmbedVisibility old.embedVisibility
    , deletedMessageVisibility = migrate_AtChat_User_DeletedMessageVisibility old.deletedMessageVisibility
    , lastEmailNotification = old.lastEmailNotification
    , lastViewedMessage =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_AnyGuildOrDmId w3_p1_k, migrate_AtChat_Id_Id w3_p1_v ))
                (SeqDict.toList old.lastViewedMessage)
            )
    , lastViewedThreadMessage =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( (\( w3_t2_0, w3_t2_1 ) ->
                        ( migrate_AtChat_Id_AnyGuildOrDmId w3_t2_0, migrate_AtChat_Id_Id w3_t2_1 )
                      )
                        w3_p1_k
                    , migrate_AtChat_Id_Id w3_p1_v
                    )
                )
                (SeqDict.toList old.lastViewedThreadMessage)
            )
    , lastDmViewed = migrate_AtChat_User_LastDmViewed old.lastDmViewed
    , lastChannelViewed =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k
                    , (\( w3_t2_0, w3_t2_1 ) -> ( migrate_AtChat_Id_Id w3_t2_0, migrate_AtChat_Id_ThreadRoute w3_t2_1 ))
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.lastChannelViewed)
            )
    , lastDiscordChannelViewed =
        SeqDict.map
            (\_ -> \( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_AtChat_Id_ThreadRoute w3_t2_1 ))
            old.lastDiscordChannelViewed
    , lastSlackChannelViewed =
        SeqDict.map
            (\_ -> \( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_AtChat_Id_ThreadRoute w3_t2_1 ))
            old.lastSlackChannelViewed
    , icon = old.icon
    , notifyOnAllMessages = SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList old.notifyOnAllMessages))
    , discordNotifyOnAllMessages = old.discordNotifyOnAllMessages
    , slackNotifyOnAllMessages = old.slackNotifyOnAllMessages
    , directMentions =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k
                    , migrate_NonemptyDict_NonemptyDict
                        (\( w3_t3_0, w3_t3_1 ) ->
                            ( migrate_AtChat_Id_Id w3_t3_0, migrate_AtChat_Id_ThreadRoute w3_t3_1 )
                        )
                        identity
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.directMentions)
            )
    , discordDirectMentions =
        SeqDict.map
            (\_ ->
                migrate_NonemptyDict_NonemptyDict
                    (\( w3_t3_0, w3_t3_1 ) -> ( w3_t3_0, migrate_AtChat_Id_ThreadRoute w3_t3_1 ))
                    identity
            )
            old.discordDirectMentions
    , slackDirectMentions =
        SeqDict.map
            (\_ ->
                migrate_NonemptyDict_NonemptyDict
                    (\( w3_t3_0, w3_t3_1 ) -> ( w3_t3_0, migrate_AtChat_Id_ThreadRoute w3_t3_1 ))
                    identity
            )
            old.slackDirectMentions
    , lastPushNotification = old.lastPushNotification
    , linkDiscordAcknowledgementIsChecked = old.linkDiscordAcknowledgementIsChecked
    , linkSlackAcknowledgementIsChecked = old.linkSlackAcknowledgementIsChecked
    , domainWhitelist = SeqSet.fromList (List.map migrate_AtChat_RichText_Domain (SeqSet.toList old.domainWhitelist))
    , emojiConfig = migrate_AtChat_Emoji_EmojiConfig old.emojiConfig
    , availableStickers = SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList old.availableStickers))
    , availableCustomEmojis = SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList old.availableCustomEmojis))
    , muteSettings = migrate_AtChat_MuteSettings_Model old.muteSettings
    , publicKey = old.publicKey
    , e2eeRisksAccepted = old.e2eeRisksAccepted
    , deleteAccountAt = old.deleteAccountAt
    , guildOrder = List.map migrate_AtChat_Id_AnyGuildId old.guildOrder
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
    Evergreen.V64.AtChat.Thread.DiscordFrontendThread
    -> Evergreen.V65.AtChat.Thread.DiscordFrontendThread
migrate_AtChat_Thread_DiscordFrontendThread old =
    { messages = migrate_AtChat_MessageArray_MessageArray identity identity old.messages
    , visibleMessages = migrate_AtChat_VisibleMessages_VisibleMessages old.visibleMessages
    , dateDividerDrawings = SeqDict.map (\_ -> migrate_AtChat_Drawing_Drawing identity) old.dateDividerDrawings
    }


migrate_AtChat_LocalState_Archived :
    Evergreen.V64.AtChat.LocalState.Archived
    -> Evergreen.V65.AtChat.LocalState.Archived
migrate_AtChat_LocalState_Archived old =
    { archivedAt = old.archivedAt
    , archivedBy = migrate_AtChat_Id_Id old.archivedBy
    }


migrate_AtChat_Thread_FrontendGenericThread :
    (old_userId -> new_userId)
    -> (old_channelId -> new_channelId)
    -> Evergreen.V64.AtChat.Thread.FrontendGenericThread old_userId old_channelId
    -> Evergreen.V65.AtChat.Thread.FrontendGenericThread new_userId new_channelId
migrate_AtChat_Thread_FrontendGenericThread migrate_userId migrate_channelId old =
    { messages = migrate_AtChat_MessageArray_MessageArray migrate_userId migrate_channelId old.messages
    , visibleMessages = migrate_AtChat_VisibleMessages_VisibleMessages old.visibleMessages
    , dateDividerDrawings = SeqDict.map (\_ -> migrate_AtChat_Drawing_Drawing migrate_userId) old.dateDividerDrawings
    }


migrate_AtChat_Emoji_EmojiConfig : Evergreen.V59.AtChat.Emoji.EmojiConfig -> Evergreen.V65.AtChat.Emoji.EmojiConfig
migrate_AtChat_Emoji_EmojiConfig old =
    { skinTone = Maybe.map migrate_AtChat_Emoji_SkinTone old.skinTone
    , lastUsedEmojis = Array.map migrate_AtChat_Emoji_EmojiOrCustomEmoji old.lastUsedEmojis
    }


migrate_AtChat_MuteSettings_Model : Evergreen.V59.AtChat.MuteSettings.Model -> Evergreen.V65.AtChat.MuteSettings.Model
migrate_AtChat_MuteSettings_Model old =
    { mutedGuilds =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_MuteSettings_MutedGuild w3_p1_v )
                )
                (SeqDict.toList old.mutedGuilds)
            )
    , mutedDms =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_MuteSettings_MutedChannel w3_p1_v )
                )
                (SeqDict.toList old.mutedDms)
            )
    , mutedDiscordGuilds = SeqDict.map (\_ -> migrate_AtChat_MuteSettings_MutedDiscordGuild) old.mutedDiscordGuilds
    , mutedDiscordDms = SeqDict.map (\_ -> migrate_AtChat_MuteSettings_IsMuted) old.mutedDiscordDms
    , mutedSlackWorkspaces =
        SeqDict.map
            (\_ -> migrate_AtChat_MuteSettings_MutedSlackWorkspace)
            old.mutedSlackWorkspaces
    , mutedSlackDms = SeqDict.map (\_ -> migrate_AtChat_MuteSettings_MutedChannel) old.mutedSlackDms
    }


migrate_AtChat_User_LastDmViewed : Evergreen.V64.AtChat.User.LastDmViewed -> Evergreen.V65.AtChat.User.LastDmViewed
migrate_AtChat_User_LastDmViewed old =
    case old of
        Evergreen.V64.AtChat.User.DmChannelLastViewed w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.User.DmChannelLastViewed
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_ThreadRoute w3_x1)

        Evergreen.V64.AtChat.User.DiscordDmChannelLastViewed w3_x0 ->
            Evergreen.V65.AtChat.User.DiscordDmChannelLastViewed w3_x0

        Evergreen.V64.AtChat.User.NoLastDmViewed ->
            Evergreen.V65.AtChat.User.NoLastDmViewed


migrate_AtChat_UserSession_LastViewedGuild :
    Evergreen.V64.AtChat.UserSession.LastViewedGuild
    -> Evergreen.V65.AtChat.UserSession.LastViewedGuild
migrate_AtChat_UserSession_LastViewedGuild old =
    case old of
        Evergreen.V64.AtChat.UserSession.LastViewedGuild w3_x0 ->
            Evergreen.V65.AtChat.UserSession.LastViewedGuild (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V64.AtChat.UserSession.LastViewedDiscordGuild w3_x0 ->
            Evergreen.V65.AtChat.UserSession.LastViewedDiscordGuild w3_x0

        Evergreen.V64.AtChat.UserSession.LastViewedSlackWorkspace w3_x0 ->
            Evergreen.V65.AtChat.UserSession.LastViewedSlackWorkspace w3_x0


migrate_AtChat_UserSession_PushSubscription :
    Evergreen.V64.AtChat.UserSession.PushSubscription
    -> Evergreen.V65.AtChat.UserSession.PushSubscription
migrate_AtChat_UserSession_PushSubscription old =
    case old of
        Evergreen.V64.AtChat.UserSession.NotSubscribed ->
            Evergreen.V65.AtChat.UserSession.NotSubscribed

        Evergreen.V64.AtChat.UserSession.Subscribed w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.UserSession.Subscribed w3_x0 w3_x1

        Evergreen.V64.AtChat.UserSession.SubscriptionError w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.UserSession.SubscriptionError w3_x0 w3_x1

        Evergreen.V64.AtChat.UserSession.SubscriptionJsException w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.UserSession.SubscriptionJsException w3_x0 w3_x1


migrate_AtChat_UserSession_Viewing_ChannelData :
    Evergreen.V64.AtChat.UserSession.Viewing_ChannelData
    -> Evergreen.V65.AtChat.UserSession.Viewing_ChannelData
migrate_AtChat_UserSession_Viewing_ChannelData old =
    { id = migrate_AtChat_Id_Viewing_ChannelId old.id
    , channelHeaderTab = Maybe.map migrate_AtChat_UserSession_ChannelHeaderTab old.channelHeaderTab
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_ChannelThreadData :
    Evergreen.V64.AtChat.UserSession.Viewing_ChannelThreadData
    -> Evergreen.V65.AtChat.UserSession.Viewing_ChannelThreadData
migrate_AtChat_UserSession_Viewing_ChannelThreadData old =
    { id = migrate_AtChat_Id_Viewing_ChannelThreadId old.id
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_DiscordChannelData :
    Evergreen.V64.AtChat.UserSession.Viewing_DiscordChannelData
    -> Evergreen.V65.AtChat.UserSession.Viewing_DiscordChannelData
migrate_AtChat_UserSession_Viewing_DiscordChannelData old =
    { id = migrate_AtChat_Id_Viewing_DiscordChannelId old.id
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_DiscordChannelThreadData :
    Evergreen.V64.AtChat.UserSession.Viewing_DiscordChannelThreadData
    -> Evergreen.V65.AtChat.UserSession.Viewing_DiscordChannelThreadData
migrate_AtChat_UserSession_Viewing_DiscordChannelThreadData old =
    { id = migrate_AtChat_Id_Viewing_DiscordChannelThreadId old.id
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_DiscordDmData :
    Evergreen.V64.AtChat.UserSession.Viewing_DiscordDmData
    -> Evergreen.V65.AtChat.UserSession.Viewing_DiscordDmData
migrate_AtChat_UserSession_Viewing_DiscordDmData old =
    { id = migrate_AtChat_Id_Viewing_DiscordDmId old.id
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_DmData :
    Evergreen.V64.AtChat.UserSession.Viewing_DmData
    -> Evergreen.V65.AtChat.UserSession.Viewing_DmData
migrate_AtChat_UserSession_Viewing_DmData old =
    { id = migrate_AtChat_Id_Viewing_DmId old.id
    , channelHeaderTab = Maybe.map migrate_AtChat_UserSession_ChannelHeaderTab old.channelHeaderTab
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_DmThreadData :
    Evergreen.V64.AtChat.UserSession.Viewing_DmThreadData
    -> Evergreen.V65.AtChat.UserSession.Viewing_DmThreadData
migrate_AtChat_UserSession_Viewing_DmThreadData old =
    { id = migrate_AtChat_Id_Viewing_DmThreadId old.id
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_SlackChannelData :
    Evergreen.V64.AtChat.UserSession.Viewing_SlackChannelData
    -> Evergreen.V65.AtChat.UserSession.Viewing_SlackChannelData
migrate_AtChat_UserSession_Viewing_SlackChannelData old =
    { id = migrate_AtChat_Id_Viewing_SlackChannelId old.id
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_SlackChannelThreadData :
    Evergreen.V64.AtChat.UserSession.Viewing_SlackChannelThreadData
    -> Evergreen.V65.AtChat.UserSession.Viewing_SlackChannelThreadData
migrate_AtChat_UserSession_Viewing_SlackChannelThreadData old =
    { id = migrate_AtChat_Id_Viewing_SlackChannelId old.id
    , threadId = migrate_AtChat_Id_Id old.threadId
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_SlackDmData :
    Evergreen.V64.AtChat.UserSession.Viewing_SlackDmData
    -> Evergreen.V65.AtChat.UserSession.Viewing_SlackDmData
migrate_AtChat_UserSession_Viewing_SlackDmData old =
    { id = migrate_AtChat_Id_Viewing_SlackDmId old.id
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_SlackDmThreadData :
    Evergreen.V64.AtChat.UserSession.Viewing_SlackDmThreadData
    -> Evergreen.V65.AtChat.UserSession.Viewing_SlackDmThreadData
migrate_AtChat_UserSession_Viewing_SlackDmThreadData old =
    { id = migrate_AtChat_Id_Viewing_SlackDmId old.id
    , threadId = migrate_AtChat_Id_Id old.threadId
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_Game_LoadedMatch : Evergreen.V64.AtChat.Game.LoadedMatch -> Evergreen.V65.AtChat.Game.LoadedMatch
migrate_AtChat_Game_LoadedMatch old =
    { gameData = migrate_AtChat_Game_BackendGameData old.gameData
    , publicLink = Maybe.map migrate_AtChat_SecretId_SecretId old.publicLink
    }


migrate_AtChat_Drawing_MessageAnchor :
    Evergreen.V64.AtChat.Drawing.MessageAnchor
    -> Evergreen.V65.AtChat.Drawing.MessageAnchor
migrate_AtChat_Drawing_MessageAnchor old =
    case old of
        Evergreen.V64.AtChat.Drawing.UserIconAnchor ->
            Evergreen.V65.AtChat.Drawing.UserIconAnchor

        Evergreen.V64.AtChat.Drawing.TimestampAnchor ->
            Evergreen.V65.AtChat.Drawing.TimestampAnchor

        Evergreen.V64.AtChat.Drawing.ImageAttachmentAnchor w3_x0 ->
            Evergreen.V65.AtChat.Drawing.ImageAttachmentAnchor (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V64.AtChat.Drawing.EmbedImageAnchor w3_x0 ->
            Evergreen.V65.AtChat.Drawing.EmbedImageAnchor w3_x0

        Evergreen.V64.AtChat.Drawing.CardAnchor ->
            Evergreen.V65.AtChat.Drawing.CardAnchor


migrate_AtChat_Emoji_UnicodeEmoji : Evergreen.V59.AtChat.Emoji.UnicodeEmoji -> Evergreen.V65.AtChat.Emoji.UnicodeEmoji
migrate_AtChat_Emoji_UnicodeEmoji old =
    case old of
        Evergreen.V59.AtChat.Emoji.UnicodeEmoji w3_x0 ->
            Evergreen.V65.AtChat.Emoji.UnicodeEmoji w3_x0


migrate_AtChat_Go_LocalChange : Evergreen.V59.AtChat.Go.LocalChange -> Evergreen.V65.AtChat.Go.LocalChange
migrate_AtChat_Go_LocalChange old =
    case old of
        Evergreen.V59.AtChat.Go.StartMatch w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Go.StartMatch w3_x0 (migrate_AtChat_Go_ValidatedSetup w3_x1)

        Evergreen.V59.AtChat.Go.Action w3_x0 ->
            Evergreen.V65.AtChat.Go.Action (migrate_AtChat_Go_ActionWithTime w3_x0)


migrate_AtChat_SheepGame_LocalChange :
    Evergreen.V64.AtChat.SheepGame.LocalChange
    -> Evergreen.V65.AtChat.SheepGame.LocalChange
migrate_AtChat_SheepGame_LocalChange old =
    case old of
        Evergreen.V64.AtChat.SheepGame.StartMatch w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.SheepGame.StartMatch w3_x0 (migrate_AtChat_SheepGame_ValidatedSetup w3_x1)

        Evergreen.V64.AtChat.SheepGame.Action w3_x0 ->
            Evergreen.V65.AtChat.SheepGame.Action (migrate_AtChat_SheepGame_ActionWithTime w3_x0)


migrate_AtChat_WordSpellingGame_LocalChange :
    Evergreen.V64.AtChat.WordSpellingGame.LocalChange
    -> Evergreen.V65.AtChat.WordSpellingGame.LocalChange
migrate_AtChat_WordSpellingGame_LocalChange old =
    case old of
        Evergreen.V64.AtChat.WordSpellingGame.StartMatch w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.WordSpellingGame.StartMatch
                w3_x0
                (migrate_AtChat_WordSpellingGame_ValidatedSetup w3_x1)

        Evergreen.V64.AtChat.WordSpellingGame.Action w3_x0 ->
            Evergreen.V65.AtChat.WordSpellingGame.Action (migrate_AtChat_WordSpellingGame_ActionWithTime w3_x0)


migrate_AtChat_Id_Viewing_DiscordChannelId :
    Evergreen.V59.AtChat.Id.Viewing_DiscordChannelId
    -> Evergreen.V65.AtChat.Id.Viewing_DiscordChannelId
migrate_AtChat_Id_Viewing_DiscordChannelId old =
    { guildId = old.guildId
    , channelId = old.channelId
    , currentUserId = old.currentUserId
    }


migrate_AtChat_Id_Viewing_SlackChannelId :
    Evergreen.V59.AtChat.Id.Viewing_SlackChannelId
    -> Evergreen.V65.AtChat.Id.Viewing_SlackChannelId
migrate_AtChat_Id_Viewing_SlackChannelId old =
    { teamId = old.teamId
    , channelId = old.channelId
    , currentUserId = old.currentUserId
    }


migrate_AtChat_Id_Viewing_SlackDmId :
    Evergreen.V59.AtChat.Id.Viewing_SlackDmId
    -> Evergreen.V65.AtChat.Id.Viewing_SlackDmId
migrate_AtChat_Id_Viewing_SlackDmId old =
    { currentUserId = old.currentUserId
    , channelId = old.channelId
    }


migrate_AtChat_Message_CallStartedData :
    (old_userId -> new_userId)
    -> Evergreen.V64.AtChat.Message.CallStartedData old_userId
    -> Evergreen.V65.AtChat.Message.CallStartedData new_userId
migrate_AtChat_Message_CallStartedData migrate_userId old =
    { startedAt = old.startedAt
    , endedAt = old.endedAt
    , startedBy = migrate_userId old.startedBy
    , joinedBy = SeqSet.fromList (List.map migrate_userId (SeqSet.toList old.joinedBy))
    , reactions =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_p1_k
                    , migrate_NonemptySet_NonemptySet migrate_userId w3_p1_v
                    )
                )
                (SeqDict.toList old.reactions)
            )
    , timestampDrawings = migrate_AtChat_Drawing_Drawing migrate_userId old.timestampDrawings
    , cardDrawings = migrate_AtChat_Drawing_Drawing migrate_userId old.cardDrawings
    , recordings = Maybe.map (migrate_AtChat_Message_CallRecording migrate_userId) old.recordings
    }


migrate_AtChat_Message_EncryptedUserTextMessageData :
    (old_userId -> new_userId)
    -> Evergreen.V64.AtChat.Message.EncryptedUserTextMessageData old_messageId old_userId
    -> Evergreen.V65.AtChat.Message.EncryptedUserTextMessageData new_messageId new_userId
migrate_AtChat_Message_EncryptedUserTextMessageData migrate_userId old =
    { createdAt = old.createdAt
    , createdBy = migrate_userId old.createdBy
    , content = migrate_AtChat_Encryption_EncryptedData old.content
    , fileHashes = old.fileHashes
    , reactions =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_p1_k
                    , migrate_NonemptySet_NonemptySet migrate_userId w3_p1_v
                    )
                )
                (SeqDict.toList old.reactions)
            )
    , editedAt = old.editedAt
    , repliedTo = migrate_AtChat_Message_RepliedTo old.repliedTo
    , drawings = Maybe.map (migrate_AtChat_Message_UserTextMessageDrawings migrate_userId) old.drawings
    }


migrate_AtChat_Message_GameStartedData :
    (old_userId -> new_userId)
    -> Evergreen.V64.AtChat.Message.GameStartedData old_userId
    -> Evergreen.V65.AtChat.Message.GameStartedData new_userId
migrate_AtChat_Message_GameStartedData migrate_userId old =
    { startedAt = old.startedAt
    , startedBy = migrate_userId old.startedBy
    , reactions =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_p1_k
                    , migrate_NonemptySet_NonemptySet migrate_userId w3_p1_v
                    )
                )
                (SeqDict.toList old.reactions)
            )
    , gameType = migrate_AtChat_Message_GameType old.gameType
    , timestampDrawings = migrate_AtChat_Drawing_Drawing migrate_userId old.timestampDrawings
    , cardDrawings = migrate_AtChat_Drawing_Drawing migrate_userId old.cardDrawings
    }


migrate_AtChat_Message_UserTextMessageData :
    (old_userId -> new_userId)
    -> (old_channelId -> new_channelId)
    -> Evergreen.V64.AtChat.Message.UserTextMessageData old_messageId old_userId old_channelId
    -> Evergreen.V65.AtChat.Message.UserTextMessageData new_messageId new_userId new_channelId
migrate_AtChat_Message_UserTextMessageData migrate_userId migrate_channelId old =
    { createdAt = old.createdAt
    , createdBy = migrate_userId old.createdBy
    , content = migrate_AtChat_Message_MessageContent migrate_userId migrate_channelId old.content
    , reactions =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_p1_k
                    , migrate_NonemptySet_NonemptySet migrate_userId w3_p1_v
                    )
                )
                (SeqDict.toList old.reactions)
            )
    , editedAt = old.editedAt
    , repliedTo = migrate_AtChat_Message_RepliedTo old.repliedTo
    , drawings = Maybe.map (migrate_AtChat_Message_UserTextMessageDrawings migrate_userId) old.drawings
    }


migrate_AtChat_Message_RepliedTo :
    Evergreen.V64.AtChat.Message.RepliedTo old_messageId
    -> Evergreen.V65.AtChat.Message.RepliedTo new_messageId
migrate_AtChat_Message_RepliedTo old =
    case old of
        Evergreen.V64.AtChat.Message.NoReply ->
            Evergreen.V65.AtChat.Message.NoReply

        Evergreen.V64.AtChat.Message.RepliedToMessage w3_x0 ->
            Evergreen.V65.AtChat.Message.RepliedToMessage (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V64.AtChat.Message.RepliedToGame w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Message.RepliedToGame
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Message_RepliedToGame w3_x1)


migrate_AtChat_Pages_Admin_EditedBackendUser :
    Evergreen.V64.AtChat.Pages.Admin.EditedBackendUser
    -> Evergreen.V65.AtChat.Pages.Admin.EditedBackendUser
migrate_AtChat_Pages_Admin_EditedBackendUser old =
    { name = old.name
    , email = old.email
    , isAdmin = old.isAdmin
    , createdAt = old.createdAt
    , deleteAccountAt = old.deleteAccountAt
    }


migrate_AtChat_UserSession_UnreadOverviewData :
    Evergreen.V64.AtChat.UserSession.UnreadOverviewData
    -> Evergreen.V65.AtChat.UserSession.UnreadOverviewData
migrate_AtChat_UserSession_UnreadOverviewData old =
    { guildChannels =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( (\( w3_t2_0, w3_t2_1 ) -> ( migrate_AtChat_Id_Id w3_t2_0, migrate_AtChat_Id_Id w3_t2_1 )) w3_p1_k
                    , (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message migrate_AtChat_Id_Id migrate_AtChat_Id_Id w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                      )
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.guildChannels)
            )
    , guildThreads =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( (\( w3_t2_0, w3_t2_1, w3_t2_2 ) ->
                        ( migrate_AtChat_Id_Id w3_t2_0, migrate_AtChat_Id_Id w3_t2_1, migrate_AtChat_Id_Id w3_t2_2 )
                      )
                        w3_p1_k
                    , (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message migrate_AtChat_Id_Id migrate_AtChat_Id_Id w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                      )
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.guildThreads)
            )
    , dmChannels =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k
                    , (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message migrate_AtChat_Id_Id migrate_AtChat_Id_Id w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                      )
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.dmChannels)
            )
    , dmThreads =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( (\( w3_t2_0, w3_t2_1 ) -> ( migrate_AtChat_Id_Id w3_t2_0, migrate_AtChat_Id_Id w3_t2_1 )) w3_p1_k
                    , (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message migrate_AtChat_Id_Id migrate_AtChat_Id_Id w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                      )
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.dmThreads)
            )
    , discordGuildChannels =
        SeqDict.map
            (\_ ->
                \w3_e1 ->
                    SeqDict.fromList
                        (List.map
                            (\( w3_p2_k, w3_p2_v ) ->
                                ( migrate_AtChat_Id_Id w3_p2_k
                                , migrate_AtChat_Message_Message identity identity w3_p2_v
                                )
                            )
                            (SeqDict.toList w3_e1)
                        )
            )
            old.discordGuildChannels
    , discordGuildThreads =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( (\( w3_t2_0, w3_t2_1, w3_t2_2 ) -> ( w3_t2_0, w3_t2_1, migrate_AtChat_Id_Id w3_t2_2 )) w3_p1_k
                    , (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message identity identity w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                      )
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.discordGuildThreads)
            )
    , discordDmChannels =
        SeqDict.map
            (\_ ->
                \w3_e1 ->
                    SeqDict.fromList
                        (List.map
                            (\( w3_p2_k, w3_p2_v ) ->
                                ( migrate_AtChat_Id_Id w3_p2_k
                                , migrate_AtChat_Message_Message identity identity w3_p2_v
                                )
                            )
                            (SeqDict.toList w3_e1)
                        )
            )
            old.discordDmChannels
    , discordUsers = SeqDict.map (\_ -> migrate_AtChat_UserSession_DiscordFrontendUser) old.discordUsers
    , slackChannels =
        SeqDict.map
            (\_ ->
                \w3_e1 ->
                    SeqDict.fromList
                        (List.map
                            (\( w3_p2_k, w3_p2_v ) ->
                                ( migrate_AtChat_Id_Id w3_p2_k
                                , migrate_AtChat_Message_Message identity identity w3_p2_v
                                )
                            )
                            (SeqDict.toList w3_e1)
                        )
            )
            old.slackChannels
    , slackThreads =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( (\( w3_t2_0, w3_t2_1, w3_t2_2 ) -> ( w3_t2_0, w3_t2_1, migrate_AtChat_Id_Id w3_t2_2 )) w3_p1_k
                    , (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message identity identity w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                      )
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.slackThreads)
            )
    , slackDmChannels =
        SeqDict.map
            (\_ ->
                \w3_e1 ->
                    SeqDict.fromList
                        (List.map
                            (\( w3_p2_k, w3_p2_v ) ->
                                ( migrate_AtChat_Id_Id w3_p2_k
                                , migrate_AtChat_Message_Message identity identity w3_p2_v
                                )
                            )
                            (SeqDict.toList w3_e1)
                        )
            )
            old.slackDmChannels
    , slackDmThreads =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_AtChat_Id_Id w3_t2_1 )) w3_p1_k
                    , (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message identity identity w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                      )
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.slackDmThreads)
            )
    }


migrate_AtChat_UserSession_ViewDiscordGuildData :
    Evergreen.V64.AtChat.UserSession.ViewDiscordGuildData old_messageId
    -> Evergreen.V65.AtChat.UserSession.ViewDiscordGuildData new_messageId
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


migrate_AtChat_Call_ConnectionId : Evergreen.V59.AtChat.Call.ConnectionId -> Evergreen.V65.AtChat.Call.ConnectionId
migrate_AtChat_Call_ConnectionId old =
    { roomId = migrate_AtChat_Call_CallId old.roomId
    , otherClientId = (\( w3_t1_0, w3_t1_1 ) -> ( migrate_AtChat_Id_Id w3_t1_0, w3_t1_1 )) old.otherClientId
    }


migrate_AtChat_Call_RecordingStatus :
    Evergreen.V59.AtChat.Call.RecordingStatus
    -> Evergreen.V65.AtChat.Call.RecordingStatus
migrate_AtChat_Call_RecordingStatus old =
    case old of
        Evergreen.V59.AtChat.Call.AskingToRecord w3_x0 ->
            Evergreen.V65.AtChat.Call.AskingToRecord
                ((\w3_r1 ->
                    { requestedBy = migrate_AtChat_Id_Id w3_r1.requestedBy
                    , requestedAt = w3_r1.requestedAt
                    , allowedBy = SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList w3_r1.allowedBy))
                    }
                 )
                    w3_x0
                )

        Evergreen.V59.AtChat.Call.RecordingDeclined w3_x0 ->
            Evergreen.V65.AtChat.Call.RecordingDeclined
                ((\w3_r1 ->
                    { requestedBy = migrate_AtChat_Id_Id w3_r1.requestedBy
                    , declinedBy = Maybe.map migrate_AtChat_Id_Id w3_r1.declinedBy
                    , declinedAt = w3_r1.declinedAt
                    }
                 )
                    w3_x0
                )

        Evergreen.V59.AtChat.Call.RecordingSince w3_x0 ->
            Evergreen.V65.AtChat.Call.RecordingSince w3_x0


migrate_AtChat_LocalState_BackupContents :
    Evergreen.V64.AtChat.LocalState.BackupContents
    -> Evergreen.V65.AtChat.LocalState.BackupContents
migrate_AtChat_LocalState_BackupContents old =
    case old of
        Evergreen.V64.AtChat.LocalState.FullBackup ->
            Evergreen.V65.AtChat.LocalState.FullBackup

        Evergreen.V64.AtChat.LocalState.SubsetBackup ->
            Evergreen.V65.AtChat.LocalState.SubsetBackup


migrate_AtChat_LocalState_LoadingDiscordChannelStep :
    (old_messages -> new_messages)
    -> Evergreen.V64.AtChat.LocalState.LoadingDiscordChannelStep old_messages
    -> Evergreen.V65.AtChat.LocalState.LoadingDiscordChannelStep new_messages
migrate_AtChat_LocalState_LoadingDiscordChannelStep migrate_messages old =
    case old of
        Evergreen.V64.AtChat.LocalState.LoadingDiscordChannelMessages ->
            Evergreen.V65.AtChat.LocalState.LoadingDiscordChannelMessages

        Evergreen.V64.AtChat.LocalState.LoadingDiscordChannelMessagesFailed w3_x0 ->
            Evergreen.V65.AtChat.LocalState.LoadingDiscordChannelMessagesFailed w3_x0

        Evergreen.V64.AtChat.LocalState.LoadingDiscordChannelAttachments w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.LocalState.LoadingDiscordChannelAttachments w3_x0 (migrate_messages w3_x1)


migrate_AtChat_Pages_Admin_TypeThatIsAlwaysInvalid :
    Evergreen.V64.AtChat.Pages.Admin.TypeThatIsAlwaysInvalid
    -> Evergreen.V65.AtChat.Pages.Admin.TypeThatIsAlwaysInvalid
migrate_AtChat_Pages_Admin_TypeThatIsAlwaysInvalid old =
    case old of
        Evergreen.V64.AtChat.Pages.Admin.TypeThatIsAlwaysInvalid ->
            Evergreen.V65.AtChat.Pages.Admin.TypeThatIsAlwaysInvalid


migrate_AtChat_Go_ActionWithTime : Evergreen.V59.AtChat.Go.ActionWithTime -> Evergreen.V65.AtChat.Go.ActionWithTime
migrate_AtChat_Go_ActionWithTime old =
    { time = old.time
    , change = migrate_AtChat_Go_Action old.change
    }


migrate_AtChat_Go_Shared : Evergreen.V59.AtChat.Go.Shared -> Evergreen.V65.AtChat.Go.Shared
migrate_AtChat_Go_Shared old =
    { board = Dict.map (\_ -> migrate_AtChat_Go_Stone) old.board
    , lastMove = old.lastMove
    , blackCaptures = old.blackCaptures
    , whiteCaptures = old.whiteCaptures
    , territoryMarks = Dict.map (\_ -> migrate_AtChat_Go_Stone) old.territoryMarks
    , currentPlayer = migrate_AtChat_Go_Stone old.currentPlayer
    , phase = migrate_AtChat_Go_Phase old.phase
    , lastAction = old.lastAction
    , timeLeft =
        Maybe.map
            (\w3_r2 ->
                { white = Quantity.unsafe (Quantity.unwrap w3_r2.white)
                , black = Quantity.unsafe (Quantity.unwrap w3_r2.black)
                }
            )
            old.timeLeft
    , history = List.map migrate_AtChat_Go_Snapshot old.history
    , joinedUserId = Maybe.map migrate_AtChat_Id_Id old.joinedUserId
    , turnCount = old.turnCount
    }


migrate_AtChat_Go_ValidatedSetup : Evergreen.V59.AtChat.Go.ValidatedSetup -> Evergreen.V65.AtChat.Go.ValidatedSetup
migrate_AtChat_Go_ValidatedSetup old =
    { width = migrate_AtChat_Go_BoardSize old.width
    , height = migrate_AtChat_Go_BoardSize old.height
    , handicap = old.handicap
    , komiHalfPoints = migrate_AtChat_Go_KomiHalfPoints old.komiHalfPoints
    , timeControl = Maybe.map migrate_AtChat_Go_TimeControl old.timeControl
    , createdBy = migrate_AtChat_Id_Id old.createdBy
    , gameCreatorPlayingAs = migrate_AtChat_Go_Stone old.gameCreatorPlayingAs
    }


migrate_AtChat_SheepGame_ActionWithTime :
    Evergreen.V64.AtChat.SheepGame.ActionWithTime
    -> Evergreen.V65.AtChat.SheepGame.ActionWithTime
migrate_AtChat_SheepGame_ActionWithTime old =
    { userId = migrate_AtChat_Id_Id old.userId
    , time = old.time
    , change = migrate_AtChat_SheepGame_Action old.change
    }


migrate_AtChat_SheepGame_Shared : Evergreen.V64.AtChat.SheepGame.Shared -> Evergreen.V65.AtChat.SheepGame.Shared
migrate_AtChat_SheepGame_Shared old =
    { phase = migrate_AtChat_SheepGame_Phase old.phase
    , answers =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k
                    , migrate_AtChat_IdArray_IdArray (Maybe.map migrate_AtChat_SheepGame_ValidatedInput) w3_p1_v
                    )
                )
                (SeqDict.toList old.answers)
            )
    , groups =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( (\( w3_t2_0, w3_t2_1 ) -> ( migrate_AtChat_Id_Id w3_t2_0, migrate_AtChat_Id_Id w3_t2_1 )) w3_p1_k
                    , w3_p1_v
                    )
                )
                (SeqDict.toList old.groups)
            )
    , notes =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, Maybe.map migrate_AtChat_SheepGame_ValidatedInput w3_p1_v )
                )
                (SeqDict.toList old.notes)
            )
    , questionsRevealed = old.questionsRevealed
    }


migrate_AtChat_SheepGame_ValidatedSetup :
    Evergreen.V64.AtChat.SheepGame.ValidatedSetup
    -> Evergreen.V65.AtChat.SheepGame.ValidatedSetup
migrate_AtChat_SheepGame_ValidatedSetup old =
    { questions = migrate_Nonempty_Nonempty migrate_AtChat_SheepGame_ValidatedInput old.questions
    , createdBy = migrate_AtChat_Id_Id old.createdBy
    }


migrate_AtChat_WordSpellingGame_ActionWithTime :
    Evergreen.V64.AtChat.WordSpellingGame.ActionWithTime
    -> Evergreen.V65.AtChat.WordSpellingGame.ActionWithTime
migrate_AtChat_WordSpellingGame_ActionWithTime old =
    { userId = migrate_AtChat_Id_Id old.userId
    , time = old.time
    , change = migrate_AtChat_WordSpellingGame_Action old.change
    }


migrate_AtChat_WordSpellingGame_Shared :
    Evergreen.V64.AtChat.WordSpellingGame.Shared
    -> Evergreen.V65.AtChat.WordSpellingGame.Shared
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
    Evergreen.V64.AtChat.WordSpellingGame.ValidatedSetup
    -> Evergreen.V65.AtChat.WordSpellingGame.ValidatedSetup
migrate_AtChat_WordSpellingGame_ValidatedSetup old =
    { timeControls = migrate_AtChat_Go_TimeControl old.timeControls
    , traySize = old.traySize
    , fullTrayBonus = old.fullTrayBonus
    , createdBy = migrate_AtChat_Id_Id old.createdBy
    , seed = old.seed
    , letters = migrate_NonemptyDict_NonemptyDict migrate_AtChat_WordSpellingGame_LetterOrWildcard identity old.letters
    , language = migrate_AtChat_WordSpellingGame_Language old.language
    , placeWordAttempts = old.placeWordAttempts
    }


migrate_AtChat_LocalState_AdminData_DiscordChannel :
    Evergreen.V64.AtChat.LocalState.AdminData_DiscordChannel
    -> Evergreen.V65.AtChat.LocalState.AdminData_DiscordChannel
migrate_AtChat_LocalState_AdminData_DiscordChannel old =
    { name = old.name
    , messageCount = old.messageCount
    , threadCount = old.threadCount
    , threadMessageCount = old.threadMessageCount
    , firstMessage = Maybe.map (migrate_AtChat_Message_Message identity identity) old.firstMessage
    , permissionOverwrites = old.permissionOverwrites
    }


migrate_AtChat_LocalState_AdminData_GuildChannel :
    Evergreen.V64.AtChat.LocalState.AdminData_GuildChannel
    -> Evergreen.V65.AtChat.LocalState.AdminData_GuildChannel
migrate_AtChat_LocalState_AdminData_GuildChannel old =
    { name = old.name
    , messageCount = old.messageCount
    }


migrate_AtChat_LocalState_CallStatus :
    Evergreen.V64.AtChat.LocalState.CallStatus
    -> Evergreen.V65.AtChat.LocalState.CallStatus
migrate_AtChat_LocalState_CallStatus old =
    case old of
        Evergreen.V64.AtChat.LocalState.NotInCall ->
            Evergreen.V65.AtChat.LocalState.NotInCall

        Evergreen.V64.AtChat.LocalState.ConnectedToCall w3_x0 ->
            Evergreen.V65.AtChat.LocalState.ConnectedToCall (migrate_AtChat_Call_CallId w3_x0)


migrate_AtChat_LocalState_LastRequest :
    Evergreen.V64.AtChat.LocalState.LastRequest
    -> Evergreen.V65.AtChat.LocalState.LastRequest
migrate_AtChat_LocalState_LastRequest old =
    case old of
        Evergreen.V64.AtChat.LocalState.NoRequestsMade ->
            Evergreen.V65.AtChat.LocalState.NoRequestsMade

        Evergreen.V64.AtChat.LocalState.LastRequest w3_x0 ->
            Evergreen.V65.AtChat.LocalState.LastRequest w3_x0


migrate_AtChat_PeerToPeer_SharedFile :
    Evergreen.V59.AtChat.PeerToPeer.SharedFile
    -> Evergreen.V65.AtChat.PeerToPeer.SharedFile
migrate_AtChat_PeerToPeer_SharedFile old =
    { guildOrDmId = migrate_AtChat_Id_GuildOrDmId old.guildOrDmId
    , fileName = old.fileName
    , fileSize = old.fileSize
    }


migrate_AtChat_LocalState_DiscordGatewayStatus :
    Evergreen.V64.AtChat.LocalState.DiscordGatewayStatus
    -> Evergreen.V65.AtChat.LocalState.DiscordGatewayStatus
migrate_AtChat_LocalState_DiscordGatewayStatus old =
    { websocketIsOpen = old.websocketIsOpen
    , failedReconnectAttempts = old.failedReconnectAttempts
    }


migrate_AtChat_Pagination_PageStatus :
    (old_a -> new_a)
    -> Evergreen.V59.AtChat.Pagination.PageStatus old_a
    -> Evergreen.V65.AtChat.Pagination.PageStatus new_a
migrate_AtChat_Pagination_PageStatus migrate_a old =
    case old of
        Evergreen.V59.AtChat.Pagination.PageLoading ->
            Evergreen.V65.AtChat.Pagination.PageLoading

        Evergreen.V59.AtChat.Pagination.PageLoaded w3_x0 ->
            Evergreen.V65.AtChat.Pagination.PageLoaded (Array.map migrate_a w3_x0)


migrate_AtChat_ToBackendLog_ToBackendLog :
    Evergreen.V59.AtChat.ToBackendLog.ToBackendLog
    -> Evergreen.V65.AtChat.ToBackendLog.ToBackendLog
migrate_AtChat_ToBackendLog_ToBackendLog old =
    case old of
        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_CheckLoginRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_CheckLoginRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_LoginWithTokenRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_LoginWithTokenRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_LoginWithTwoFactorRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_LoginWithTwoFactorRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_LoginWithRecoveryPasswordRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_LoginWithRecoveryPasswordRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_GetLoginTokenRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_GetLoginTokenRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_AdminToBackend ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_AdminToBackend

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_LogOutRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_LogOutRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_TwoFactorToBackend ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_TwoFactorToBackend

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_JoinGuildByInviteRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_JoinGuildByInviteRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_FinishUserCreationRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_FinishUserCreationRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_AiChatToBackend ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_AiChatToBackend

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_ReloadDataRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_ReloadDataRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_LinkDiscordRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_LinkDiscordRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_LinkSlackRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_LinkSlackRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_ProfilePictureEditorToBackend ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_ProfilePictureEditorToBackend

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_AdminDataRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_AdminDataRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_GetPublicGoMatchRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_GetPublicGoMatchRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_ExportChannelRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_ExportChannelRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_ImportChannelRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_ImportChannelRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_SharePeerToPeerFileRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_SharePeerToPeerFileRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_PeerToPeerDownloadRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_PeerToPeerDownloadRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_Invalid ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_Invalid

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_Admin ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_Admin

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SendMessage ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SendMessage

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_Discord_SendMessage ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_Discord_SendMessage

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_Slack_SendMessage ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_Slack_SendMessage

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_Slack_SendEditMessage ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_Slack_SendEditMessage

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_Slack_UnlinkUser ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_Slack_UnlinkUser

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_Slack_ReloadUser ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_Slack_ReloadUser

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_NewChannel ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_NewChannel

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_EditChannel ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_EditChannel

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_DeleteChannel ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_DeleteChannel

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_EditGuildName ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_EditGuildName

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_DeleteGuild ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_DeleteGuild

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_LeaveGuild ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_LeaveGuild

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_NewInviteLink ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_NewInviteLink

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_DeleteInviteLink ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_DeleteInviteLink

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_BanMember ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_BanMember

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_NewGuild ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_NewGuild

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_MemberTyping ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_MemberTyping

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_AddReactionEmoji ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_AddReactionEmoji

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_RemoveReactionEmoji ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_RemoveReactionEmoji

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SendEditMessage ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SendEditMessage

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_Discord_SendEditGuildMessage ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_Discord_SendEditGuildMessage

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_Discord_SendEditDmMessage ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_Discord_SendEditDmMessage

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_MemberEditTyping ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_MemberEditTyping

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetLastViewed ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetLastViewed

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_DeleteMessage ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_DeleteMessage

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_CurrentlyViewing ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_CurrentlyViewing

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetName ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetName

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_LoadChannelMessages ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_LoadChannelMessages

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_LoadThreadMessages ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_LoadThreadMessages

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_Discord_LoadChannelMessages ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_Discord_LoadChannelMessages

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_Slack_LoadChannelMessages ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_Slack_LoadChannelMessages

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_Slack_LoadThreadMessages ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_Slack_LoadThreadMessages

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_Discord_LoadThreadMessages ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_Discord_LoadThreadMessages

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetGuildNotificationLevel ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetGuildNotificationLevel

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetDiscordGuildNotificationLevel ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetDiscordGuildNotificationLevel

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetNotificationMode ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetNotificationMode

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_ExpandUserOptionSection ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_ExpandUserOptionSection

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetSheepGameQuestions ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetSheepGameQuestions

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_CollapseUserOptionSection ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_CollapseUserOptionSection

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetEmailNotifications ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetEmailNotifications

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetEmbedVisibility ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetEmbedVisibility

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetDeletedMessageVisibility ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetDeletedMessageVisibility

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_ScheduleAccountDeletion ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_ScheduleAccountDeletion

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_CancelAccountDeletion ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_CancelAccountDeletion

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_RegisterPushSubscription ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_RegisterPushSubscription

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_TextEditor ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_TextEditor

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_UnlinkDiscordUser ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_UnlinkDiscordUser

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_StartReloadingDiscordUser ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_StartReloadingDiscordUser

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_LinkDiscordAcknowledgementIsChecked ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_LinkDiscordAcknowledgementIsChecked

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_LinkSlackAcknowledgementIsChecked ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_LinkSlackAcknowledgementIsChecked

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetDomainWhitelist ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetDomainWhitelist

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetEmojiSkinTone ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetEmojiSkinTone

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetUserColor ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetUserColor

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_AddCustomEmojisAndStickersToUser ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_AddCustomEmojisAndStickersToUser

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_VoiceChatChange ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_VoiceChatChange

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_Game ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_Game

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_Drawing ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_Drawing

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteChannel ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteChannel

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteThread ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteThread

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteDiscordChannel ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteDiscordChannel

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteDiscordThread ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteDiscordThread

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteGuild ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteGuild

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteDiscordGuild ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteDiscordGuild

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetSlackWorkspaceNotificationLevel ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetSlackWorkspaceNotificationLevel

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteSlackWorkspace ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteSlackWorkspace

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteSlackChannel ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteSlackChannel

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteSlackThread ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteSlackThread

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteDiscordDm ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteDiscordDm

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteSlackDm ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteSlackDm

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteSlackDmThread ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetMuteSlackDmThread

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_RequestE2ee ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_RequestE2ee

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_CancelE2eeRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_CancelE2eeRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_DeclineE2eeRequest ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_DeclineE2eeRequest

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetPublicKey ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetPublicKey

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_EncryptOldMessages ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_EncryptOldMessages

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_DisableE2ee ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_DisableE2ee

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_DecryptOldMessages ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_DecryptOldMessages

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetE2eeRisksAccepted ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetE2eeRisksAccepted

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SetGuildOrder ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SetGuildOrder

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_AcceptE2ee ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_AcceptE2ee

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SendEncryptedMessage ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SendEncryptedMessage

        Evergreen.V59.AtChat.ToBackendLog.ToBackendLog_Local_SendEncryptedEditMessage ->
            Evergreen.V65.AtChat.ToBackendLog.ToBackendLog_Local_SendEncryptedEditMessage


migrate_AtChat_User_BackendUserStatus :
    Evergreen.V64.AtChat.User.BackendUserStatus
    -> Evergreen.V65.AtChat.User.BackendUserStatus
migrate_AtChat_User_BackendUserStatus old =
    case old of
        Evergreen.V64.AtChat.User.DeletedUser ->
            Evergreen.V65.AtChat.User.DeletedUser

        Evergreen.V64.AtChat.User.UserHasEmail w3_x0 ->
            Evergreen.V65.AtChat.User.UserHasEmail w3_x0


migrate_AtChat_MuteSettings_MutedChannel :
    Evergreen.V59.AtChat.MuteSettings.MutedChannel
    -> Evergreen.V65.AtChat.MuteSettings.MutedChannel
migrate_AtChat_MuteSettings_MutedChannel old =
    { mutedChannel = migrate_AtChat_MuteSettings_IsMuted old.mutedChannel
    , mutedThreads =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_MuteSettings_IsMuted w3_p1_v ))
                (SeqDict.toList old.mutedThreads)
            )
    }


migrate_AtChat_MuteSettings_MutedDiscordGuild :
    Evergreen.V59.AtChat.MuteSettings.MutedDiscordGuild
    -> Evergreen.V65.AtChat.MuteSettings.MutedDiscordGuild
migrate_AtChat_MuteSettings_MutedDiscordGuild old =
    { mutedGuild = migrate_AtChat_MuteSettings_IsMuted old.mutedGuild
    , channels = SeqDict.map (\_ -> migrate_AtChat_MuteSettings_MutedChannel) old.channels
    }


migrate_AtChat_MuteSettings_MutedGuild :
    Evergreen.V59.AtChat.MuteSettings.MutedGuild
    -> Evergreen.V65.AtChat.MuteSettings.MutedGuild
migrate_AtChat_MuteSettings_MutedGuild old =
    { mutedGuild = migrate_AtChat_MuteSettings_IsMuted old.mutedGuild
    , channels =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_MuteSettings_MutedChannel w3_p1_v )
                )
                (SeqDict.toList old.channels)
            )
    }


migrate_AtChat_MuteSettings_MutedSlackWorkspace :
    Evergreen.V59.AtChat.MuteSettings.MutedSlackWorkspace
    -> Evergreen.V65.AtChat.MuteSettings.MutedSlackWorkspace
migrate_AtChat_MuteSettings_MutedSlackWorkspace old =
    { mutedWorkspace = migrate_AtChat_MuteSettings_IsMuted old.mutedWorkspace
    , channels = SeqDict.map (\_ -> migrate_AtChat_MuteSettings_MutedChannel) old.channels
    }


migrate_AtChat_UserSession_ChannelHeaderTab :
    Evergreen.V64.AtChat.UserSession.ChannelHeaderTab
    -> Evergreen.V65.AtChat.UserSession.ChannelHeaderTab
migrate_AtChat_UserSession_ChannelHeaderTab old =
    case old of
        Evergreen.V64.AtChat.UserSession.ChannelHeaderTab_VoiceChat ->
            Evergreen.V65.AtChat.UserSession.ChannelHeaderTab_VoiceChat

        Evergreen.V64.AtChat.UserSession.ChannelHeaderTab_Games w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.UserSession.ChannelHeaderTab_Games
                (Maybe.map migrate_AtChat_Id_Id w3_x0)
                (Maybe.map migrate_AtChat_Message_RepliedToGame w3_x1)

        Evergreen.V64.AtChat.UserSession.ChannelHeaderTab_ChannelDescription ->
            Evergreen.V65.AtChat.UserSession.ChannelHeaderTab_ChannelDescription

        Evergreen.V64.AtChat.UserSession.ChannelHeaderTab_Draw ->
            Evergreen.V65.AtChat.UserSession.ChannelHeaderTab_Draw


migrate_AtChat_UserSession_PreviouslyLastViewedMessage :
    Evergreen.V64.AtChat.UserSession.PreviouslyLastViewedMessage old_messageId
    -> Evergreen.V65.AtChat.UserSession.PreviouslyLastViewedMessage new_messageId
migrate_AtChat_UserSession_PreviouslyLastViewedMessage old =
    case old of
        Evergreen.V64.AtChat.UserSession.DontCare ->
            Evergreen.V65.AtChat.UserSession.DontCare

        Evergreen.V64.AtChat.UserSession.PreviouslyLastViewedMessage w3_x0 ->
            Evergreen.V65.AtChat.UserSession.PreviouslyLastViewedMessage (migrate_AtChat_Id_Id w3_x0)


migrate_AtChat_Id_Viewing_ChannelThreadId :
    Evergreen.V59.AtChat.Id.Viewing_ChannelThreadId
    -> Evergreen.V65.AtChat.Id.Viewing_ChannelThreadId
migrate_AtChat_Id_Viewing_ChannelThreadId old =
    { guildId = migrate_AtChat_Id_Id old.guildId
    , channelId = migrate_AtChat_Id_Id old.channelId
    , threadId = migrate_AtChat_Id_Id old.threadId
    }


migrate_AtChat_Id_Viewing_DiscordChannelThreadId :
    Evergreen.V59.AtChat.Id.Viewing_DiscordChannelThreadId
    -> Evergreen.V65.AtChat.Id.Viewing_DiscordChannelThreadId
migrate_AtChat_Id_Viewing_DiscordChannelThreadId old =
    { guildId = old.guildId
    , channelId = old.channelId
    , currentUserId = old.currentUserId
    , threadId = migrate_AtChat_Id_Id old.threadId
    }


migrate_AtChat_Id_Viewing_DmThreadId :
    Evergreen.V59.AtChat.Id.Viewing_DmThreadId
    -> Evergreen.V65.AtChat.Id.Viewing_DmThreadId
migrate_AtChat_Id_Viewing_DmThreadId old =
    { otherUserId = migrate_AtChat_Id_Id old.otherUserId
    , threadId = migrate_AtChat_Id_Id old.threadId
    }


migrate_AtChat_Game_BackendGameData :
    Evergreen.V64.AtChat.Game.BackendGameData
    -> Evergreen.V65.AtChat.Game.BackendGameData
migrate_AtChat_Game_BackendGameData old =
    case old of
        Evergreen.V64.AtChat.Game.GameData_Go w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Game.GameData_Go
                (migrate_AtChat_Go_ValidatedSetup w3_x0)
                (Array.map migrate_AtChat_Go_ActionWithTime w3_x1)

        Evergreen.V64.AtChat.Game.GameData_WordSpellingGame w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Game.GameData_WordSpellingGame
                (migrate_AtChat_WordSpellingGame_ValidatedSetup w3_x0)
                (Array.map migrate_AtChat_WordSpellingGame_ActionWithTime w3_x1)
                (migrate_AtChat_WordSpellingGame_Shared w3_x2)

        Evergreen.V64.AtChat.Game.GameData_SheepGame w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.Game.GameData_SheepGame
                (migrate_AtChat_SheepGame_ValidatedSetup w3_x0)
                (Array.map migrate_AtChat_SheepGame_ActionWithTime w3_x1)
                (migrate_AtChat_SheepGame_Shared w3_x2)


migrate_AtChat_Message_CallRecording :
    (old_userId -> new_userId)
    -> Evergreen.V64.AtChat.Message.CallRecording old_userId
    -> Evergreen.V65.AtChat.Message.CallRecording new_userId
migrate_AtChat_Message_CallRecording migrate_userId old =
    { startedAt = old.startedAt
    , participants = migrate_NonemptySet_NonemptySet migrate_userId old.participants
    , files = List.map (migrate_AtChat_Message_CallRecordingFile migrate_userId) old.files
    , finishedUploading = SeqSet.fromList (List.map migrate_userId (SeqSet.toList old.finishedUploading))
    , zip = Maybe.map migrate_AtChat_Message_CallRecordingZip old.zip
    }


migrate_AtChat_Message_UserTextMessageDrawings :
    (old_userId -> new_userId)
    -> Evergreen.V64.AtChat.Message.UserTextMessageDrawings old_userId
    -> Evergreen.V65.AtChat.Message.UserTextMessageDrawings new_userId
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
    Evergreen.V64.AtChat.Message.RepliedToGame
    -> Evergreen.V65.AtChat.Message.RepliedToGame
migrate_AtChat_Message_RepliedToGame old =
    case old of
        Evergreen.V64.AtChat.Message.RepliedTo_WordSpellingGameMove w3_x0 ->
            Evergreen.V65.AtChat.Message.RepliedTo_WordSpellingGameMove w3_x0

        Evergreen.V64.AtChat.Message.RepliedTo_SheepGameAnswer w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Message.RepliedTo_SheepGameAnswer
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)

        Evergreen.V64.AtChat.Message.RepliedTo_SheepGameNotes w3_x0 ->
            Evergreen.V65.AtChat.Message.RepliedTo_SheepGameNotes (migrate_AtChat_Id_Id w3_x0)


migrate_AtChat_Go_Action : Evergreen.V59.AtChat.Go.Action -> Evergreen.V65.AtChat.Go.Action
migrate_AtChat_Go_Action old =
    case old of
        Evergreen.V59.AtChat.Go.PlaceStone w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Go.PlaceStone w3_x0 w3_x1

        Evergreen.V59.AtChat.Go.PassTurn ->
            Evergreen.V65.AtChat.Go.PassTurn

        Evergreen.V59.AtChat.Go.MarkTerritory w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Go.MarkTerritory w3_x0 w3_x1

        Evergreen.V59.AtChat.Go.FinishedMarking ->
            Evergreen.V65.AtChat.Go.FinishedMarking

        Evergreen.V59.AtChat.Go.AcceptTerritory ->
            Evergreen.V65.AtChat.Go.AcceptTerritory

        Evergreen.V59.AtChat.Go.RejectTerritory ->
            Evergreen.V65.AtChat.Go.RejectTerritory

        Evergreen.V59.AtChat.Go.Joined w3_x0 ->
            Evergreen.V65.AtChat.Go.Joined (migrate_AtChat_Id_Id w3_x0)


migrate_AtChat_Go_Phase : Evergreen.V59.AtChat.Go.Phase -> Evergreen.V65.AtChat.Go.Phase
migrate_AtChat_Go_Phase old =
    case old of
        Evergreen.V59.AtChat.Go.Playing w3_x0 ->
            Evergreen.V65.AtChat.Go.Playing w3_x0

        Evergreen.V59.AtChat.Go.Marking ->
            Evergreen.V65.AtChat.Go.Marking

        Evergreen.V59.AtChat.Go.Confirming ->
            Evergreen.V65.AtChat.Go.Confirming

        Evergreen.V59.AtChat.Go.Scored w3_x0 ->
            Evergreen.V65.AtChat.Go.Scored w3_x0


migrate_AtChat_Go_Snapshot : Evergreen.V59.AtChat.Go.Snapshot -> Evergreen.V65.AtChat.Go.Snapshot
migrate_AtChat_Go_Snapshot old =
    { board = Dict.map (\_ -> migrate_AtChat_Go_Stone) old.board
    , currentPlayer = migrate_AtChat_Go_Stone old.currentPlayer
    , blackCaptures = old.blackCaptures
    , whiteCaptures = old.whiteCaptures
    }


migrate_AtChat_Go_Stone : Evergreen.V59.AtChat.Go.Stone -> Evergreen.V65.AtChat.Go.Stone
migrate_AtChat_Go_Stone old =
    case old of
        Evergreen.V59.AtChat.Go.Black ->
            Evergreen.V65.AtChat.Go.Black

        Evergreen.V59.AtChat.Go.White ->
            Evergreen.V65.AtChat.Go.White


migrate_AtChat_Go_BoardSize : Evergreen.V59.AtChat.Go.BoardSize -> Evergreen.V65.AtChat.Go.BoardSize
migrate_AtChat_Go_BoardSize old =
    case old of
        Evergreen.V59.AtChat.Go.BoardSize w3_x0 ->
            Evergreen.V65.AtChat.Go.BoardSize w3_x0


migrate_AtChat_Go_KomiHalfPoints : Evergreen.V59.AtChat.Go.KomiHalfPoints -> Evergreen.V65.AtChat.Go.KomiHalfPoints
migrate_AtChat_Go_KomiHalfPoints old =
    case old of
        Evergreen.V59.AtChat.Go.KomiHalfPoints w3_x0 ->
            Evergreen.V65.AtChat.Go.KomiHalfPoints w3_x0


migrate_AtChat_Go_TimeControl : Evergreen.V59.AtChat.Go.TimeControl -> Evergreen.V65.AtChat.Go.TimeControl
migrate_AtChat_Go_TimeControl old =
    { mainTime = Quantity.unsafe (Quantity.unwrap old.mainTime)
    , increment = Quantity.unsafe (Quantity.unwrap old.increment)
    }


migrate_AtChat_SheepGame_Action : Evergreen.V64.AtChat.SheepGame.Action -> Evergreen.V65.AtChat.SheepGame.Action
migrate_AtChat_SheepGame_Action old =
    case old of
        Evergreen.V64.AtChat.SheepGame.SubmittedAnswer w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.SheepGame.SubmittedAnswer
                (migrate_AtChat_Id_Id w3_x0)
                (Maybe.map migrate_AtChat_SheepGame_ValidatedInput w3_x1)

        Evergreen.V64.AtChat.SheepGame.LockedAnswers ->
            Evergreen.V65.AtChat.SheepGame.LockedAnswers

        Evergreen.V64.AtChat.SheepGame.UnlockedAnswers ->
            Evergreen.V65.AtChat.SheepGame.UnlockedAnswers

        Evergreen.V64.AtChat.SheepGame.ChangedGroup w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.SheepGame.ChangedGroup (migrate_AtChat_Id_Id w3_x0) (migrate_AtChat_Id_Id w3_x1) w3_x2

        Evergreen.V64.AtChat.SheepGame.ChangedNotes w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.SheepGame.ChangedNotes
                (migrate_AtChat_Id_Id w3_x0)
                (Maybe.map migrate_AtChat_SheepGame_ValidatedInput w3_x1)

        Evergreen.V64.AtChat.SheepGame.FinishedGrouping ->
            Evergreen.V65.AtChat.SheepGame.FinishedGrouping

        Evergreen.V64.AtChat.SheepGame.ChangedQuestionsRevealed w3_x0 ->
            Evergreen.V65.AtChat.SheepGame.ChangedQuestionsRevealed (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V64.AtChat.SheepGame.AddedReaction w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.SheepGame.AddedReaction
                (migrate_AtChat_SheepGame_ReactionTarget w3_x0)
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x1)

        Evergreen.V64.AtChat.SheepGame.RemovedReaction w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.SheepGame.RemovedReaction
                (migrate_AtChat_SheepGame_ReactionTarget w3_x0)
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x1)


migrate_AtChat_SheepGame_Phase : Evergreen.V64.AtChat.SheepGame.Phase -> Evergreen.V65.AtChat.SheepGame.Phase
migrate_AtChat_SheepGame_Phase old =
    case old of
        Evergreen.V64.AtChat.SheepGame.Answering ->
            Evergreen.V65.AtChat.SheepGame.Answering

        Evergreen.V64.AtChat.SheepGame.Grouping ->
            Evergreen.V65.AtChat.SheepGame.Grouping

        Evergreen.V64.AtChat.SheepGame.Revealing ->
            Evergreen.V65.AtChat.SheepGame.Revealing


migrate_AtChat_SheepGame_ValidatedInput :
    Evergreen.V64.AtChat.SheepGame.ValidatedInput
    -> Evergreen.V65.AtChat.SheepGame.ValidatedInput
migrate_AtChat_SheepGame_ValidatedInput old =
    { text =
        migrate_Nonempty_Nonempty
            (migrate_AtChat_RichText_RichText migrate_AtChat_Id_Id migrate_AtChat_Id_Id)
            old.text
    , attachedFiles =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                (SeqDict.toList old.attachedFiles)
            )
    , reactions = migrate_AtChat_SheepGame_Reactions old.reactions
    }


migrate_AtChat_WordSpellingGame_Action :
    Evergreen.V64.AtChat.WordSpellingGame.Action
    -> Evergreen.V65.AtChat.WordSpellingGame.Action
migrate_AtChat_WordSpellingGame_Action old =
    case old of
        Evergreen.V64.AtChat.WordSpellingGame.PlaceWord w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.WordSpellingGame.PlaceWord
                (migrate_AtChat_WordSpellingGame_PlacedWord w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_WordSpellingGame_IsValid w3_x1)

        Evergreen.V64.AtChat.WordSpellingGame.ReplaceTrayOrPass ->
            Evergreen.V65.AtChat.WordSpellingGame.ReplaceTrayOrPass

        Evergreen.V64.AtChat.WordSpellingGame.JoinGame ->
            Evergreen.V65.AtChat.WordSpellingGame.JoinGame

        Evergreen.V64.AtChat.WordSpellingGame.Premove w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.WordSpellingGame.Premove
                (migrate_AtChat_WordSpellingGame_PlacedWord w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_WordSpellingGame_IsValid w3_x1)

        Evergreen.V64.AtChat.WordSpellingGame.CancelPremove ->
            Evergreen.V65.AtChat.WordSpellingGame.CancelPremove

        Evergreen.V64.AtChat.WordSpellingGame.AddedReaction w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.WordSpellingGame.AddedReaction
                (migrate_AtChat_WordSpellingGame_ReactionTarget w3_x0)
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x1)

        Evergreen.V64.AtChat.WordSpellingGame.RemovedReaction w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.WordSpellingGame.RemovedReaction
                (migrate_AtChat_WordSpellingGame_ReactionTarget w3_x0)
                (migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_x1)


migrate_AtChat_WordSpellingGame_AnimatedPlacement :
    Evergreen.V64.AtChat.WordSpellingGame.AnimatedPlacement
    -> Evergreen.V65.AtChat.WordSpellingGame.AnimatedPlacement
migrate_AtChat_WordSpellingGame_AnimatedPlacement old =
    { startTime = old.startTime
    , cells =
        List.map
            (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_AtChat_WordSpellingGame_LetterOrWildcard w3_t2_1 ))
            old.cells
    , isValid = migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_WordSpellingGame_IsValid old.isValid
    }


migrate_AtChat_WordSpellingGame_LetterOrWildcard :
    Evergreen.V64.AtChat.WordSpellingGame.LetterOrWildcard
    -> Evergreen.V65.AtChat.WordSpellingGame.LetterOrWildcard
migrate_AtChat_WordSpellingGame_LetterOrWildcard old =
    case old of
        Evergreen.V64.AtChat.WordSpellingGame.Letter w3_x0 ->
            Evergreen.V65.AtChat.WordSpellingGame.Letter (migrate_AtChat_WordSpellingGame_Letter w3_x0)

        Evergreen.V64.AtChat.WordSpellingGame.Wildcard ->
            Evergreen.V65.AtChat.WordSpellingGame.Wildcard


migrate_AtChat_WordSpellingGame_Player :
    Evergreen.V64.AtChat.WordSpellingGame.Player
    -> Evergreen.V65.AtChat.WordSpellingGame.Player
migrate_AtChat_WordSpellingGame_Player old =
    { userId = migrate_AtChat_Id_Id old.userId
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
    Evergreen.V64.AtChat.WordSpellingGame.ReactionTarget
    -> Evergreen.V65.AtChat.WordSpellingGame.ReactionTarget
migrate_AtChat_WordSpellingGame_ReactionTarget old =
    case old of
        Evergreen.V64.AtChat.WordSpellingGame.MoveReaction w3_x0 ->
            Evergreen.V65.AtChat.WordSpellingGame.MoveReaction w3_x0


migrate_AtChat_WordSpellingGame_Reactions :
    Evergreen.V64.AtChat.WordSpellingGame.Reactions
    -> Evergreen.V65.AtChat.WordSpellingGame.Reactions
migrate_AtChat_WordSpellingGame_Reactions old =
    SeqDict.fromList
        (List.map
            (\( w3_p1_k, w3_p1_v ) ->
                ( migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_p1_k
                , migrate_NonemptySet_NonemptySet migrate_AtChat_Id_Id w3_p1_v
                )
            )
            (SeqDict.toList old)
        )


migrate_AtChat_WordSpellingGame_Language :
    Evergreen.V64.AtChat.WordSpellingGame.Language
    -> Evergreen.V65.AtChat.WordSpellingGame.Language
migrate_AtChat_WordSpellingGame_Language old =
    case old of
        Evergreen.V64.AtChat.WordSpellingGame.English ->
            Evergreen.V65.AtChat.WordSpellingGame.English

        Evergreen.V64.AtChat.WordSpellingGame.Swedish ->
            Evergreen.V65.AtChat.WordSpellingGame.Swedish


migrate_AtChat_SheepGame_ReactionTarget :
    Evergreen.V64.AtChat.SheepGame.ReactionTarget
    -> Evergreen.V65.AtChat.SheepGame.ReactionTarget
migrate_AtChat_SheepGame_ReactionTarget old =
    case old of
        Evergreen.V64.AtChat.SheepGame.AnswerReaction w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.SheepGame.AnswerReaction (migrate_AtChat_Id_Id w3_x0) (migrate_AtChat_Id_Id w3_x1)

        Evergreen.V64.AtChat.SheepGame.NotesReaction w3_x0 ->
            Evergreen.V65.AtChat.SheepGame.NotesReaction (migrate_AtChat_Id_Id w3_x0)


migrate_AtChat_SheepGame_Reactions :
    Evergreen.V64.AtChat.SheepGame.Reactions
    -> Evergreen.V65.AtChat.SheepGame.Reactions
migrate_AtChat_SheepGame_Reactions old =
    SeqDict.fromList
        (List.map
            (\( w3_p1_k, w3_p1_v ) ->
                ( migrate_AtChat_Emoji_EmojiOrCustomEmoji w3_p1_k
                , migrate_NonemptySet_NonemptySet migrate_AtChat_Id_Id w3_p1_v
                )
            )
            (SeqDict.toList old)
        )


migrate_AtChat_WordSpellingGame_IsValid :
    Evergreen.V64.AtChat.WordSpellingGame.IsValid
    -> Evergreen.V65.AtChat.WordSpellingGame.IsValid
migrate_AtChat_WordSpellingGame_IsValid old =
    case old of
        Evergreen.V64.AtChat.WordSpellingGame.IsValid w3_x0 ->
            Evergreen.V65.AtChat.WordSpellingGame.IsValid w3_x0

        Evergreen.V64.AtChat.WordSpellingGame.IsNotValid ->
            Evergreen.V65.AtChat.WordSpellingGame.IsNotValid


migrate_AtChat_WordSpellingGame_PlacedWord :
    Evergreen.V64.AtChat.WordSpellingGame.PlacedWord
    -> Evergreen.V65.AtChat.WordSpellingGame.PlacedWord
migrate_AtChat_WordSpellingGame_PlacedWord old =
    { start = old.start
    , isVertical = old.isVertical
    , letters = migrate_Nonempty_Nonempty migrate_AtChat_WordSpellingGame_LetterOrWildcard old.letters
    }


migrate_AtChat_WordSpellingGame_Letter :
    Evergreen.V64.AtChat.WordSpellingGame.Letter
    -> Evergreen.V65.AtChat.WordSpellingGame.Letter
migrate_AtChat_WordSpellingGame_Letter old =
    case old of
        Evergreen.V64.AtChat.WordSpellingGame.LetterChar w3_x0 ->
            Evergreen.V65.AtChat.WordSpellingGame.LetterChar w3_x0


migrate_AtChat_WordSpellingGame_PlacementResult :
    Evergreen.V64.AtChat.WordSpellingGame.PlacementResult
    -> Evergreen.V65.AtChat.WordSpellingGame.PlacementResult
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
