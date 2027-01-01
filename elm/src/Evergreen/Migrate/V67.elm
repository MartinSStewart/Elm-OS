module Evergreen.Migrate.V67 exposing (migrate_Ui_ScreenRecording, model)

{-| How a Model saved by version 66 becomes one of version 67 (changed: AtChat.LoggedInData, AtChat.Model, AtChat.Types.UiId, TextInputMultiline.Style; new: AtChat.Composer, AtChat.ConversationId, AtChat.Edit, AtChat.Mention, TextInputMultiline.Content, TextInputMultiline.Segment; gone: AtChat.Composing).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. Where there's a guess
after it, check that, and delete the word and its comment. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V67.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 67 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V59.Aac, Evergreen.V64.About.Types, Evergreen.V60.AppList, Evergreen.V66.AsciiCollab, Evergreen.V64.AsciiCollab.LocalGrid, Evergreen.V64.AsciiCollab.Types, Evergreen.V59.AtChat.BackendMsgLog, Evergreen.V65.AtChat.Call, Evergreen.V59.AtChat.ChannelDescription, Evergreen.V59.AtChat.ChannelName, Evergreen.V59.AtChat.CssPixels, Evergreen.V64.AtChat.CustomEmoji, Evergreen.V59.AtChat.Discord, Evergreen.V59.AtChat.DiscordUserData, Evergreen.V65.AtChat.DmChannel, Evergreen.V65.AtChat.DmChannelId, Evergreen.V65.AtChat.Drawing, Evergreen.V59.AtChat.Effect.Http, Evergreen.V59.AtChat.Effect.Lamdera, Evergreen.V59.AtChat.Effect.Time, Evergreen.V59.AtChat.Effect.Websocket, Evergreen.V59.AtChat.EmailAddress, Evergreen.V64.AtChat.Embed, Evergreen.V65.AtChat.Emoji, Evergreen.V59.AtChat.Encryption, Evergreen.V59.AtChat.FileName, Evergreen.V64.AtChat.FileStatus, Evergreen.V65.AtChat.Game, Evergreen.V65.AtChat.Go, Evergreen.V59.AtChat.GuildName, Evergreen.V65.AtChat.Id, Evergreen.V59.AtChat.IdArray, Evergreen.V65.AtChat.LinkedAndOtherDiscordUsers, Evergreen.V59.AtChat.Local, Evergreen.V65.AtChat.LocalState, Evergreen.V65.AtChat.Log, Evergreen.V59.AtChat.MembersAndOwner, Evergreen.V65.AtChat.Message, Evergreen.V65.AtChat.MessageArray, Evergreen.V65.AtChat.MuteSettings, Evergreen.V65.AtChat.Pages.Admin, Evergreen.V65.AtChat.Pagination, Evergreen.V65.AtChat.PeerToPeer, Evergreen.V59.AtChat.PersonName, Evergreen.V59.AtChat.Ports, Evergreen.V59.AtChat.Postmark, Evergreen.V65.AtChat.Protocol, Evergreen.V59.AtChat.Range, Evergreen.V65.AtChat.RichText, Evergreen.V59.AtChat.SafeFloat, Evergreen.V59.AtChat.SecretId, Evergreen.V59.AtChat.SessionIdHash, Evergreen.V65.AtChat.SetViewing, Evergreen.V65.AtChat.SheepGame, Evergreen.V59.AtChat.Slack, Evergreen.V64.AtChat.Sticker, Evergreen.V65.AtChat.TextEditor, Evergreen.V65.AtChat.Thread, Evergreen.V59.AtChat.TimeInMinutes, Evergreen.V65.AtChat.ToBackendLog, Evergreen.V59.AtChat.UInt64, Evergreen.V59.AtChat.Url, Evergreen.V65.AtChat.User, Evergreen.V59.AtChat.UserAgent, Evergreen.V59.AtChat.UserColor, Evergreen.V65.AtChat.UserSession, Evergreen.V65.AtChat.VisibleMessages, Evergreen.V65.AtChat.WordSpellingGame, Evergreen.V59.AtChat.X25519, Evergreen.V63.Atlas, Evergreen.V63.Audio, Evergreen.V63.Audio.SourceId, Evergreen.V63.AudioFile, Evergreen.V64.Blogs, Evergreen.V63.Blogs.PostId, Evergreen.V64.Blogs.Types, Evergreen.V64.Bluesky, Evergreen.V63.Bluesky.Api, Evergreen.V63.Bluesky.Did, Evergreen.V63.Bluesky.PostUri, Evergreen.V64.Bluesky.Types, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V64.Calculator, Evergreen.V64.Calculator.Types, Evergreen.V63.Calendar, Evergreen.V61.Calendar.ICal, Evergreen.V63.Calendar.LinkId, Evergreen.V64.Calendar.Types, Evergreen.V61.Calendar.Zone, Evergreen.V64.Chess, Evergreen.V63.Chess.Api, Evergreen.V64.Chess.Board, Evergreen.V59.Chess.Bot, Evergreen.V63.Chess.Computer, Evergreen.V63.Chess.GameId, Evergreen.V63.Chess.History, Evergreen.V59.Chess.Rules, Evergreen.V59.Chess.Sounds, Evergreen.V59.Chess.Stream, Evergreen.V64.Chess.Types, Evergreen.V63.Chess.UserId, Evergreen.V66.Code, Evergreen.V34.Code.Annotate, Evergreen.V60.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V60.Code.Module, Evergreen.V63.Code.StashId, Evergreen.V64.Code.Types, Evergreen.V60.Code.Undo, Evergreen.V66.CodeEditor, Evergreen.V60.CodeEditor.Declarations, Evergreen.V66.CodeEditor.Document, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V60.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V60.Compiler.Parse.Declaration, Evergreen.V60.Compiler.Parse.Module, Evergreen.V64.Coord, Evergreen.V29.Data.Map, Evergreen.V64.DebugInfo.Types, Evergreen.V64.Display, Evergreen.V53.Drawing, Evergreen.V64.Editor.Types, Evergreen.V63.Effect, Evergreen.V66.ElmSyntax, Evergreen.V56.Elmboy, Evergreen.V64.Email, Evergreen.V63.Email.Imap, Evergreen.V64.Email.Types, Evergreen.V63.Email.Uid, Evergreen.V56.Emoji, Evergreen.V64.FilePicker.Types, Evergreen.V66.GameBoy, Evergreen.V57.GameBoy.Catalogue, Evergreen.V66.GameBoy.Types, Evergreen.V59.Generated.PackageSources, Evergreen.V63.Git.CommitHash, Evergreen.V64.Git.Types, Evergreen.V64.HackerNews, Evergreen.V64.HackerNews.Types, Evergreen.V46.HostMessage, Evergreen.V64.Image, Evergreen.V65.ImageCache, Evergreen.V60.Inspect, Evergreen.V65.Install, Evergreen.V65.Install.Types, Evergreen.V66.Interpreter.Machine, Evergreen.V66.Interpreter.Program, Evergreen.V66.Interpreter.Shims, Evergreen.V60.Interpreter.Syntax, Evergreen.V66.Interpreter.Types, Evergreen.V57.Layout, Evergreen.V64.LiveVideo, Evergreen.V64.MediaViewer.Types, Evergreen.V64.MediaViewer.Videos, Evergreen.V65.Microphone, Evergreen.V64.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V64.MidiViewer.Types, Evergreen.V57.ModelViewer, Evergreen.V64.ModelViewer.Types, Evergreen.V56.Mp3, Evergreen.V61.Mp4, Evergreen.V61.MsgHistory, Evergreen.V63.Music, Evergreen.V56.Music.Archive, Evergreen.V63.Music.SongId, Evergreen.V64.Music.Types, Evergreen.V64.Network, Evergreen.V29.Network.Ipv4, Evergreen.V64.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V64.News.Types, Evergreen.V59.Nonempty, Evergreen.V52.NonemptyArray, Evergreen.V59.NonemptyDict, Evergreen.V59.NonemptySet, Evergreen.V59.NonemptyString, Evergreen.V58.Notifications, Evergreen.V59.OneOrGreater, Evergreen.V62.Opus, Evergreen.V64.Opus.Encoder, Evergreen.V64.Paint, Evergreen.V64.Paint.Types, Evergreen.V56.PictureInfo, Evergreen.V64.Reddit, Evergreen.V64.Reddit.Api, Evergreen.V63.Reddit.CommentId, Evergreen.V63.Reddit.PostId, Evergreen.V64.Reddit.Types, Evergreen.V66.Replay, Evergreen.V66.Replay.Stepper, Evergreen.V66.Replay.Types, Evergreen.V66.Rules.AllConstructors, Evergreen.V60.Rules.Ast, Evergreen.V66.Rules.Config, Evergreen.V62.Rules.Halts, Evergreen.V62.Rules.Halts.SizeChange, Evergreen.V66.Rules.Local, Evergreen.V66.Rules.ModuleHeaders, Evergreen.V60.Rules.OnlyOwnUiIds, Evergreen.V66.Rules.Project, Evergreen.V60.Rules.QualifiedImports, Evergreen.V66.Rules.Run, Evergreen.V66.Rules.UnusedCode, Evergreen.V66.Rules.UnusedExports, Evergreen.V64.SavedPictures, Evergreen.V56.Scroll, Evergreen.V57.SoundVolume, Evergreen.V58.SourceCode, Evergreen.V56.Spreadsheet, Evergreen.V64.Spreadsheet.Types, Evergreen.V66.Sprite, Evergreen.V58.Sprites, Evergreen.V56.StartupSound, Evergreen.V64.Streamed, Evergreen.V63.Syncthing, Evergreen.V63.Syncthing.DeviceId, Evergreen.V63.Syncthing.FolderId, Evergreen.V56.Syncthing.Protobuf, Evergreen.V63.Syncthing.Protocol, Evergreen.V64.Syncthing.Types, Evergreen.V66.TextInput, Evergreen.V57.TicTacToe, Evergreen.V64.TicTacToe.Types, Evergreen.V66.TypeCheck, Evergreen.V60.TypeCheck.Changes, Evergreen.V66.TypeCheck.Run, Evergreen.V66.TypeCheck.Saved, Evergreen.V54.Units, Evergreen.V64.VectorEditor, Evergreen.V49.VectorEditor.Fill, Evergreen.V64.VectorEditor.Types, Evergreen.V64.VideoFile, Evergreen.V64.VideoFile.FileId, Evergreen.V64.VideoStream, Evergreen.V61.Vorbis, Evergreen.V63.Weather, Evergreen.V64.Weather.Types, Evergreen.V64.WebViewer, Evergreen.V64.WebViewer.Picture, Evergreen.V64.WebViewer.Types, Evergreen.V64.Wikipedia, Evergreen.V56.Wikipedia.Api, Evergreen.V64.Wikipedia.Types, Evergreen.V66.Workers, Evergreen.V64.WorldMap, Evergreen.V59.WorldMap.Api, Evergreen.V64.WorldMap.Types, Evergreen.V61.Xm, Evergreen.V66.YouTube, Evergreen.V66.YouTube.Api, Evergreen.V63.YouTube.Bilibili, Evergreen.V66.YouTube.Player, Evergreen.V62.YouTube.Subtitles, Evergreen.V66.YouTube.Types, Evergreen.V66.YouTube.Vimeo.
A function of version 67 can still be called as `Evergreen.V67.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Evergreen.V52.NonemptyArray
import Evergreen.V59.AtChat.Encryption
import Evergreen.V64.AtChat.Types
import Evergreen.V66.AtChat
import Evergreen.V66.FilePicker
import Evergreen.V66.Main
import Evergreen.V66.MediaViewer
import Evergreen.V66.PictureZoom
import Evergreen.V66.TextInputMultiline
import Evergreen.V66.Ui
import Evergreen.V66.UiId
import Evergreen.V66.Workers
import Evergreen.V67.AtChat
import Evergreen.V67.AtChat.Types
import Evergreen.V67.FilePicker
import Evergreen.V67.Main
import Evergreen.V67.MediaViewer
import Evergreen.V67.PictureZoom
import Evergreen.V67.Syncthing
import Evergreen.V67.TextInputMultiline
import Evergreen.V67.Ui
import Evergreen.V67.UiId
import Evergreen.V67.Workers
import Interned
import LargeData
import Quantity
import SeqDict
import SeqSet


model : Evergreen.V66.Main.Model -> Evergreen.V67.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V66.Main.Model -> Evergreen.V67.Main.Model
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
    , syncthing = Evergreen.V67.Syncthing.init
    , atChat = migrate_AtChat_Model old.atChat
    , replay = old.replay
    , msgHistory = old.msgHistory
    , calendar = old.calendar
    , youTube = old.youTube
    }


migrate_Workers_Job : Evergreen.V66.Workers.Job -> Evergreen.V67.Workers.Job
migrate_Workers_Job old =
    case old of
        Evergreen.V66.Workers.SelfTest list ->
            Evergreen.V67.Workers.SelfTest list

        Evergreen.V66.Workers.TypeCheck job ->
            Evergreen.V67.Workers.TypeCheck job

        Evergreen.V66.Workers.TypeCheckDeclarations declarationsJob ->
            Evergreen.V67.Workers.TypeCheckDeclarations declarationsJob

        Evergreen.V66.Workers.TypeCheckRules rulesJob ->
            Evergreen.V67.Workers.TypeCheckRules rulesJob

        Evergreen.V66.Workers.DecodePicture int largeData ->
            Evergreen.V67.Workers.DecodePicture int largeData

        Evergreen.V66.Workers.StudyPicture largeData ->
            Evergreen.V67.Workers.StudyPicture largeData

        Evergreen.V66.Workers.UnlockPicture int bytes largeData ->
            Evergreen.V67.Workers.UnlockPicture int bytes largeData

        Evergreen.V66.Workers.ShieldFile record largeData ->
            Evergreen.V67.Workers.ShieldFile record largeData

        Evergreen.V66.Workers.WorkOutChessMove job ->
            Evergreen.V67.Workers.WorkOutChessMove job


migrate_AtChat_Model : Evergreen.V66.AtChat.Model -> Evergreen.V67.AtChat.Model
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


migrate_FilePicker_Model : Evergreen.V66.FilePicker.Model -> Evergreen.V67.FilePicker.Model
migrate_FilePicker_Model old =
    Maybe.map (\w3_r2 -> { for = migrate_UiId_App w3_r2.for, tab = w3_r2.tab }) old


migrate_Main_PowerAction : Evergreen.V66.Main.PowerAction -> Evergreen.V67.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V66.Main.PowerOff ->
            Evergreen.V67.Main.PowerOff

        Evergreen.V66.Main.Restart ->
            Evergreen.V67.Main.Restart


migrate_Main_ScreenCapture : Evergreen.V66.Main.ScreenCapture -> Evergreen.V67.Main.ScreenCapture
migrate_Main_ScreenCapture old =
    case old of
        Evergreen.V66.Main.PrintScreenHeld w3_x0 ->
            Evergreen.V67.Main.PrintScreenHeld
                ((\w3_r1 ->
                    { display = w3_r1.display
                    , screenshot = migrate_Ui_Screenshot w3_r1.screenshot
                    , since = w3_r1.since
                    }
                 )
                    w3_x0
                )

        Evergreen.V66.Main.Recording w3_x0 ->
            Evergreen.V67.Main.Recording
                ((\w3_r1 -> { display = w3_r1.display, recording = migrate_Ui_ScreenRecording w3_r1.recording }) w3_x0)


migrate_MediaViewer_Item : Evergreen.V66.MediaViewer.Item -> Evergreen.V67.MediaViewer.Item
migrate_MediaViewer_Item old =
    case old of
        Evergreen.V66.MediaViewer.Recording w3_x0 ->
            Evergreen.V67.MediaViewer.Recording (LargeData.migrate w3_x0)

        Evergreen.V66.MediaViewer.SavedPicture w3_x0 ->
            Evergreen.V67.MediaViewer.SavedPicture w3_x0

        Evergreen.V66.MediaViewer.Video w3_x0 ->
            Evergreen.V67.MediaViewer.Video w3_x0


migrate_MediaViewer_Model : Evergreen.V66.MediaViewer.Model -> Evergreen.V67.MediaViewer.Model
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


migrate_PictureZoom_Model : Evergreen.V66.PictureZoom.Model -> Evergreen.V67.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_Ui_LazyCache : Evergreen.V66.Ui.LazyCache old_id -> Evergreen.V67.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V67.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V66.Ui.Model old_id -> Evergreen.V67.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState = migrate_Ui_UiState migrate_id old.uiState
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_Ui_Source : Evergreen.V66.Ui.Source -> Evergreen.V67.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_UiId_App : Evergreen.V66.UiId.App -> Evergreen.V67.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V66.UiId.AboutApp ->
            Evergreen.V67.UiId.AboutApp

        Evergreen.V66.UiId.NewsApp ->
            Evergreen.V67.UiId.NewsApp

        Evergreen.V66.UiId.HackerNewsApp ->
            Evergreen.V67.UiId.HackerNewsApp

        Evergreen.V66.UiId.EmailApp ->
            Evergreen.V67.UiId.EmailApp

        Evergreen.V66.UiId.WebViewerApp ->
            Evergreen.V67.UiId.WebViewerApp

        Evergreen.V66.UiId.AsciiCollabApp ->
            Evergreen.V67.UiId.AsciiCollabApp

        Evergreen.V66.UiId.CalculatorApp ->
            Evergreen.V67.UiId.CalculatorApp

        Evergreen.V66.UiId.TicTacToeApp ->
            Evergreen.V67.UiId.TicTacToeApp

        Evergreen.V66.UiId.PaintApp ->
            Evergreen.V67.UiId.PaintApp

        Evergreen.V66.UiId.VectorEditorApp ->
            Evergreen.V67.UiId.VectorEditorApp

        Evergreen.V66.UiId.EditorApp ->
            Evergreen.V67.UiId.EditorApp

        Evergreen.V66.UiId.CodeApp ->
            Evergreen.V67.UiId.CodeApp

        Evergreen.V66.UiId.MediaViewerApp ->
            Evergreen.V67.UiId.MediaViewerApp

        Evergreen.V66.UiId.InstallApp ->
            Evergreen.V67.UiId.InstallApp

        Evergreen.V66.UiId.GitApp ->
            Evergreen.V67.UiId.GitApp

        Evergreen.V66.UiId.ModelViewerApp ->
            Evergreen.V67.UiId.ModelViewerApp

        Evergreen.V66.UiId.MidiViewerApp ->
            Evergreen.V67.UiId.MidiViewerApp

        Evergreen.V66.UiId.DebugApp ->
            Evergreen.V67.UiId.DebugApp

        Evergreen.V66.UiId.NetworkApp ->
            Evergreen.V67.UiId.NetworkApp

        Evergreen.V66.UiId.WeatherApp ->
            Evergreen.V67.UiId.WeatherApp

        Evergreen.V66.UiId.ChessApp ->
            Evergreen.V67.UiId.ChessApp

        Evergreen.V66.UiId.BlueskyApp ->
            Evergreen.V67.UiId.BlueskyApp

        Evergreen.V66.UiId.BlogsApp ->
            Evergreen.V67.UiId.BlogsApp

        Evergreen.V66.UiId.RedditApp ->
            Evergreen.V67.UiId.RedditApp

        Evergreen.V66.UiId.GameBoyApp ->
            Evergreen.V67.UiId.GameBoyApp

        Evergreen.V66.UiId.WorldMapApp ->
            Evergreen.V67.UiId.WorldMapApp

        Evergreen.V66.UiId.WikipediaApp ->
            Evergreen.V67.UiId.WikipediaApp

        Evergreen.V66.UiId.MusicApp ->
            Evergreen.V67.UiId.MusicApp

        Evergreen.V66.UiId.SpreadsheetApp ->
            Evergreen.V67.UiId.SpreadsheetApp

        Evergreen.V66.UiId.SyncthingApp ->
            Evergreen.V67.UiId.SyncthingApp

        Evergreen.V66.UiId.AtChatApp ->
            Evergreen.V67.UiId.AtChatApp

        Evergreen.V66.UiId.CalendarApp ->
            Evergreen.V67.UiId.CalendarApp

        Evergreen.V66.UiId.YouTubeApp ->
            Evergreen.V67.UiId.YouTubeApp


migrate_UiId_UiId : Evergreen.V66.UiId.UiId -> Evergreen.V67.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V66.UiId.DebugInfo w3_x0 ->
            Evergreen.V67.UiId.DebugInfo w3_x0

        Evergreen.V66.UiId.About w3_x0 ->
            Evergreen.V67.UiId.About w3_x0

        Evergreen.V66.UiId.Editor w3_x0 ->
            Evergreen.V67.UiId.Editor w3_x0

        Evergreen.V66.UiId.Weather w3_x0 ->
            Evergreen.V67.UiId.Weather w3_x0

        Evergreen.V66.UiId.PowerOffButton ->
            Evergreen.V67.UiId.PowerOffButton

        Evergreen.V66.UiId.RestartButton ->
            Evergreen.V67.UiId.RestartButton

        Evergreen.V66.UiId.ConfirmPowerButton ->
            Evergreen.V67.UiId.ConfirmPowerButton

        Evergreen.V66.UiId.CancelPowerButton ->
            Evergreen.V67.UiId.CancelPowerButton

        Evergreen.V66.UiId.RetryJobButton w3_x0 ->
            Evergreen.V67.UiId.RetryJobButton w3_x0

        Evergreen.V66.UiId.StopJobButton w3_x0 ->
            Evergreen.V67.UiId.StopJobButton w3_x0

        Evergreen.V66.UiId.NotificationButton w3_x0 ->
            Evergreen.V67.UiId.NotificationButton w3_x0

        Evergreen.V66.UiId.BrightnessDownButton ->
            Evergreen.V67.UiId.BrightnessDownButton

        Evergreen.V66.UiId.BrightnessUpButton ->
            Evergreen.V67.UiId.BrightnessUpButton

        Evergreen.V66.UiId.VolumeDownButton ->
            Evergreen.V67.UiId.VolumeDownButton

        Evergreen.V66.UiId.VolumeUpButton ->
            Evergreen.V67.UiId.VolumeUpButton

        Evergreen.V66.UiId.MuteButton ->
            Evergreen.V67.UiId.MuteButton

        Evergreen.V66.UiId.TestSoundButton ->
            Evergreen.V67.UiId.TestSoundButton

        Evergreen.V66.UiId.OlderSoundDriverButton ->
            Evergreen.V67.UiId.OlderSoundDriverButton

        Evergreen.V66.UiId.Network w3_x0 ->
            Evergreen.V67.UiId.Network w3_x0

        Evergreen.V66.UiId.Calculator w3_x0 ->
            Evergreen.V67.UiId.Calculator w3_x0

        Evergreen.V66.UiId.TicTacToe w3_x0 ->
            Evergreen.V67.UiId.TicTacToe w3_x0

        Evergreen.V66.UiId.Paint w3_x0 ->
            Evergreen.V67.UiId.Paint w3_x0

        Evergreen.V66.UiId.Code w3_x0 ->
            Evergreen.V67.UiId.Code w3_x0

        Evergreen.V66.UiId.News w3_x0 ->
            Evergreen.V67.UiId.News w3_x0

        Evergreen.V66.UiId.HackerNews w3_x0 ->
            Evergreen.V67.UiId.HackerNews w3_x0

        Evergreen.V66.UiId.AsciiCollab w3_x0 ->
            Evergreen.V67.UiId.AsciiCollab w3_x0

        Evergreen.V66.UiId.Email w3_x0 ->
            Evergreen.V67.UiId.Email w3_x0

        Evergreen.V66.UiId.WebViewer w3_x0 ->
            Evergreen.V67.UiId.WebViewer w3_x0

        Evergreen.V66.UiId.MediaViewer w3_x0 ->
            Evergreen.V67.UiId.MediaViewer w3_x0

        Evergreen.V66.UiId.Install w3_x0 ->
            Evergreen.V67.UiId.Install w3_x0

        Evergreen.V66.UiId.Git w3_x0 ->
            Evergreen.V67.UiId.Git w3_x0

        Evergreen.V66.UiId.ModelViewer w3_x0 ->
            Evergreen.V67.UiId.ModelViewer w3_x0

        Evergreen.V66.UiId.MidiViewer w3_x0 ->
            Evergreen.V67.UiId.MidiViewer w3_x0

        Evergreen.V66.UiId.VectorEditor w3_x0 ->
            Evergreen.V67.UiId.VectorEditor w3_x0

        Evergreen.V66.UiId.Chess w3_x0 ->
            Evergreen.V67.UiId.Chess w3_x0

        Evergreen.V66.UiId.Bluesky w3_x0 ->
            Evergreen.V67.UiId.Bluesky w3_x0

        Evergreen.V66.UiId.Blogs w3_x0 ->
            Evergreen.V67.UiId.Blogs w3_x0

        Evergreen.V66.UiId.Reddit w3_x0 ->
            Evergreen.V67.UiId.Reddit w3_x0

        Evergreen.V66.UiId.GameBoy w3_x0 ->
            Evergreen.V67.UiId.GameBoy w3_x0

        Evergreen.V66.UiId.WorldMap w3_x0 ->
            Evergreen.V67.UiId.WorldMap w3_x0

        Evergreen.V66.UiId.Wikipedia w3_x0 ->
            Evergreen.V67.UiId.Wikipedia w3_x0

        Evergreen.V66.UiId.Music w3_x0 ->
            Evergreen.V67.UiId.Music w3_x0

        Evergreen.V66.UiId.Spreadsheet w3_x0 ->
            Evergreen.V67.UiId.Spreadsheet w3_x0

        Evergreen.V66.UiId.Syncthing w3_x0 ->
            Evergreen.V67.UiId.AppListPanel

        Evergreen.V66.UiId.AtChat w3_x0 ->
            Evergreen.V67.UiId.AtChat (migrate_AtChat_Types_UiId w3_x0)

        Evergreen.V66.UiId.Replay w3_x0 ->
            Evergreen.V67.UiId.Replay w3_x0

        Evergreen.V66.UiId.Calendar w3_x0 ->
            Evergreen.V67.UiId.Calendar w3_x0

        Evergreen.V66.UiId.SaveablePicture w3_x0 ->
            Evergreen.V67.UiId.SaveablePicture w3_x0

        Evergreen.V66.UiId.SavePictureButton w3_x0 ->
            Evergreen.V67.UiId.SavePictureButton w3_x0

        Evergreen.V66.UiId.PictureZoomOverlay ->
            Evergreen.V67.UiId.PictureZoomOverlay

        Evergreen.V66.UiId.FilePicker w3_x0 ->
            Evergreen.V67.UiId.FilePicker w3_x0

        Evergreen.V66.UiId.YouTube w3_x0 ->
            Evergreen.V67.UiId.YouTube w3_x0

        Evergreen.V66.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V67.UiId.UiSourceMapLine w3_x0

        Evergreen.V66.UiId.Lazy w3_x0 ->
            Evergreen.V67.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V66.UiId.AppListOverlay ->
            Evergreen.V67.UiId.AppListOverlay

        Evergreen.V66.UiId.AppListStart w3_x0 ->
            Evergreen.V67.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V66.UiId.AppListPanel ->
            Evergreen.V67.UiId.AppListPanel

        Evergreen.V66.UiId.WindowCloseButton w3_x0 ->
            Evergreen.V67.UiId.WindowCloseButton (migrate_UiId_App w3_x0)

        Evergreen.V66.UiId.WindowMuteButton w3_x0 ->
            Evergreen.V67.UiId.WindowMuteButton (migrate_UiId_App w3_x0)

        Evergreen.V66.UiId.WindowVolumeSlider w3_x0 ->
            Evergreen.V67.UiId.WindowVolumeSlider (migrate_UiId_App w3_x0)

        Evergreen.V66.UiId.AppListChooseKey ->
            Evergreen.V67.UiId.AppListChooseKey

        Evergreen.V66.UiId.AppListText ->
            Evergreen.V67.UiId.AppListText


migrate_AtChat_CallVideoId : Evergreen.V66.AtChat.CallVideoId -> Evergreen.V67.AtChat.CallVideoId
migrate_AtChat_CallVideoId old =
    { sender = old.sender
    , source = migrate_AtChat_CallVideoSource old.source
    }


migrate_AtChat_Connection : Evergreen.V66.AtChat.Connection -> Evergreen.V67.AtChat.Connection
migrate_AtChat_Connection old =
    case old of
        Evergreen.V66.AtChat.Disconnected w3_x0 ->
            Evergreen.V67.AtChat.Disconnected w3_x0

        Evergreen.V66.AtChat.WaitingForId ->
            Evergreen.V67.AtChat.WaitingForId

        Evergreen.V66.AtChat.Connecting ->
            Evergreen.V67.AtChat.Connecting

        Evergreen.V66.AtChat.Connected ->
            Evergreen.V67.AtChat.Connected

        Evergreen.V66.AtChat.Outdated w3_x0 ->
            Evergreen.V67.AtChat.Outdated w3_x0


migrate_AtChat_Decrypted : Evergreen.V66.AtChat.Decrypted -> Evergreen.V67.AtChat.Decrypted
migrate_AtChat_Decrypted old =
    SeqDict.fromList
        (List.map
            (\( w3_p1_k, w3_p1_v ) ->
                ( migrate_AtChat_Encryption_EncryptedData w3_p1_k, Maybe.map migrate_AtChat_Content w3_p1_v )
            )
            (SeqDict.toList old)
        )


migrate_AtChat_MicrophoneState : Evergreen.V66.AtChat.MicrophoneState -> Evergreen.V67.AtChat.MicrophoneState
migrate_AtChat_MicrophoneState old =
    case old of
        Evergreen.V66.AtChat.MicrophoneOff w3_x0 ->
            Evergreen.V67.AtChat.MicrophoneOff w3_x0

        Evergreen.V66.AtChat.MicrophoneOn w3_x0 ->
            Evergreen.V67.AtChat.MicrophoneOn w3_x0


migrate_AtChat_PictureState : Evergreen.V66.AtChat.PictureState -> Evergreen.V67.AtChat.PictureState
migrate_AtChat_PictureState old =
    case old of
        Evergreen.V66.AtChat.PictureLoading ->
            Evergreen.V67.AtChat.PictureLoading

        Evergreen.V66.AtChat.PictureLoaded w3_x0 ->
            Evergreen.V67.AtChat.PictureLoaded w3_x0

        Evergreen.V66.AtChat.PictureFailed ->
            Evergreen.V67.AtChat.PictureFailed


migrate_AtChat_State : Evergreen.V66.AtChat.State -> Evergreen.V67.AtChat.State
migrate_AtChat_State old =
    case old of
        Evergreen.V66.AtChat.CheckingLogin ->
            Evergreen.V67.AtChat.CheckingLogin

        Evergreen.V66.AtChat.LoginForm w3_x0 ->
            Evergreen.V67.AtChat.LoginForm (migrate_AtChat_LoginStep w3_x0)

        Evergreen.V66.AtChat.LoggedIn w3_x0 ->
            Evergreen.V67.AtChat.LoggedIn (migrate_AtChat_LoggedInData w3_x0)


migrate_Ui_ScreenRecording : Evergreen.V66.Ui.ScreenRecording -> Evergreen.V67.Ui.ScreenRecording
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


migrate_Ui_Screenshot : Evergreen.V66.Ui.Screenshot -> Evergreen.V67.Ui.Screenshot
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


migrate_PictureZoom_Zoom : Evergreen.V66.PictureZoom.Zoom -> Evergreen.V67.PictureZoom.Zoom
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


migrate_Ui_UiState : (old_id -> new_id) -> Evergreen.V66.Ui.UiState old_id -> Evergreen.V67.Ui.UiState new_id
migrate_Ui_UiState migrate_id old =
    case old of
        Evergreen.V66.Ui.UiState w3_x0 ->
            Evergreen.V67.Ui.UiState
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, migrate_Ui_ElementState w3_p1_v ))
                        (SeqDict.toList w3_x0)
                    )
                )


migrate_AtChat_Types_UiId : Evergreen.V64.AtChat.Types.UiId -> Evergreen.V67.AtChat.Types.UiId
migrate_AtChat_Types_UiId old =
    case old of
        Evergreen.V64.AtChat.Types.AppFrame ->
            Evergreen.V67.AtChat.Types.AppFrame

        Evergreen.V64.AtChat.Types.EmailInput ->
            Evergreen.V67.AtChat.Types.EmailInput

        Evergreen.V64.AtChat.Types.CodeInput ->
            Evergreen.V67.AtChat.Types.CodeInput

        Evergreen.V64.AtChat.Types.NameInput ->
            Evergreen.V67.AtChat.Types.NameInput

        Evergreen.V64.AtChat.Types.SubmitButton ->
            Evergreen.V67.AtChat.Types.SubmitButton

        Evergreen.V64.AtChat.Types.StartOverButton ->
            Evergreen.V67.AtChat.Types.StartOverButton

        Evergreen.V64.AtChat.Types.ChannelButton w3_x0 w3_x1 ->
            Evergreen.V67.AtChat.Types.ChannelButton w3_x0 w3_x1

        Evergreen.V64.AtChat.Types.DmButton w3_x0 ->
            Evergreen.V67.AtChat.Types.DmButton w3_x0

        Evergreen.V64.AtChat.Types.BackButton ->
            Evergreen.V67.AtChat.Types.BackButton

        Evergreen.V64.AtChat.Types.OlderMessagesButton ->
            Evergreen.V67.AtChat.Types.OlderMessagesButton

        Evergreen.V64.AtChat.Types.MessageInput ->
            Evergreen.V67.AtChat.Types.MessageInput

        Evergreen.V64.AtChat.Types.SendButton ->
            Evergreen.V67.AtChat.Types.SendButton

        Evergreen.V64.AtChat.Types.CancelButton ->
            Evergreen.V67.AtChat.Types.CancelButton

        Evergreen.V64.AtChat.Types.SidebarViewport ->
            Evergreen.V67.AtChat.Types.SidebarViewport

        Evergreen.V64.AtChat.Types.MessagesViewport ->
            Evergreen.V67.AtChat.Types.MessagesViewport

        Evergreen.V64.AtChat.Types.MessageLink w3_x0 ->
            Evergreen.V67.AtChat.Types.MessageLink w3_x0

        Evergreen.V64.AtChat.Types.MessageHover w3_x0 ->
            Evergreen.V67.AtChat.Types.MessageHover w3_x0

        Evergreen.V64.AtChat.Types.ReplyButton w3_x0 ->
            Evergreen.V67.AtChat.Types.ReplyButton w3_x0

        Evergreen.V64.AtChat.Types.ThreadButton w3_x0 ->
            Evergreen.V67.AtChat.Types.ThreadButton w3_x0

        Evergreen.V64.AtChat.Types.EditButton w3_x0 ->
            Evergreen.V67.AtChat.Types.EditButton w3_x0

        Evergreen.V64.AtChat.Types.DeleteButton w3_x0 ->
            Evergreen.V67.AtChat.Types.DeleteButton w3_x0

        Evergreen.V64.AtChat.Types.QuickReaction w3_x0 w3_x1 ->
            Evergreen.V67.AtChat.Types.QuickReaction w3_x0 w3_x1

        Evergreen.V64.AtChat.Types.ReactionButton w3_x0 w3_x1 ->
            Evergreen.V67.AtChat.Types.ReactionButton w3_x0 w3_x1

        Evergreen.V64.AtChat.Types.PictureButton w3_x0 w3_x1 ->
            Evergreen.V67.AtChat.Types.PictureButton w3_x0 w3_x1

        Evergreen.V64.AtChat.Types.SearchInput ->
            Evergreen.V67.AtChat.Types.SearchInput

        Evergreen.V64.AtChat.Types.ThreadListButton w3_x0 w3_x1 w3_x2 ->
            Evergreen.V67.AtChat.Types.ThreadListButton w3_x0 w3_x1 w3_x2

        Evergreen.V64.AtChat.Types.DmThreadListButton w3_x0 w3_x1 ->
            Evergreen.V67.AtChat.Types.DmThreadListButton w3_x0 w3_x1

        Evergreen.V64.AtChat.Types.PrivateKeyInput ->
            Evergreen.V67.AtChat.Types.PrivateKeyInput

        Evergreen.V64.AtChat.Types.PrivateKeyButton ->
            Evergreen.V67.AtChat.Types.PrivateKeyButton

        Evergreen.V64.AtChat.Types.AcceptE2eeButton ->
            Evergreen.V67.AtChat.Types.AcceptE2eeButton

        Evergreen.V64.AtChat.Types.DeclineE2eeButton ->
            Evergreen.V67.AtChat.Types.DeclineE2eeButton

        Evergreen.V64.AtChat.Types.CancelE2eeButton ->
            Evergreen.V67.AtChat.Types.CancelE2eeButton

        Evergreen.V64.AtChat.Types.RequestE2eeButton ->
            Evergreen.V67.AtChat.Types.RequestE2eeButton

        Evergreen.V64.AtChat.Types.AttachButton ->
            Evergreen.V67.AtChat.Types.AttachButton

        Evergreen.V64.AtChat.Types.RemoveAttachmentButton w3_x0 ->
            Evergreen.V67.AtChat.Types.RemoveAttachmentButton w3_x0

        Evergreen.V64.AtChat.Types.CallButton ->
            Evergreen.V67.AtChat.Types.CallButton

        Evergreen.V64.AtChat.Types.MicrophoneButton ->
            Evergreen.V67.AtChat.Types.MicrophoneButton

        Evergreen.V64.AtChat.Types.CallVideoButton w3_x0 ->
            Evergreen.V67.AtChat.Types.CallVideoButton w3_x0


migrate_UiId_LazyKey : Evergreen.V66.UiId.LazyKey -> Evergreen.V67.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V66.UiId.Restored ->
            Evergreen.V67.UiId.Restored


migrate_AtChat_CallVideoSource : Evergreen.V66.AtChat.CallVideoSource -> Evergreen.V67.AtChat.CallVideoSource
migrate_AtChat_CallVideoSource old =
    case old of
        Evergreen.V66.AtChat.Camera ->
            Evergreen.V67.AtChat.Camera

        Evergreen.V66.AtChat.Screen ->
            Evergreen.V67.AtChat.Screen


migrate_AtChat_Content : Evergreen.V66.AtChat.Content -> Evergreen.V67.AtChat.Content
migrate_AtChat_Content old =
    old


migrate_AtChat_Encryption_EncryptedData :
    Evergreen.V59.AtChat.Encryption.EncryptedData old_a
    -> Evergreen.V59.AtChat.Encryption.EncryptedData new_a
migrate_AtChat_Encryption_EncryptedData old =
    case old of
        Evergreen.V59.AtChat.Encryption.EncryptedData w3_x0 ->
            Evergreen.V59.AtChat.Encryption.EncryptedData w3_x0


migrate_AtChat_LoggedInData : Evergreen.V66.AtChat.LoggedInData -> Evergreen.V67.AtChat.LoggedInData
migrate_AtChat_LoggedInData old =
    { local = old.local
    , selected = old.selected
    , thread = old.thread
    , composers = SeqDict.empty
    , confirmingDelete = Nothing
    , highlighted = Nothing
    , revealed = SeqSet.empty
    , scrolledUp = False
    , newBelow = 0
    , mention = Nothing
    , calls = SeqDict.map (\_ -> migrate_AtChat_CallPeers) old.calls
    }


migrate_AtChat_LoginStep : Evergreen.V66.AtChat.LoginStep -> Evergreen.V67.AtChat.LoginStep
migrate_AtChat_LoginStep old =
    case old of
        Evergreen.V66.AtChat.EnterEmail w3_x0 ->
            Evergreen.V67.AtChat.EnterEmail w3_x0

        Evergreen.V66.AtChat.EnterCode w3_x0 w3_x1 ->
            Evergreen.V67.AtChat.EnterCode w3_x0 w3_x1

        Evergreen.V66.AtChat.EnterTwoFactorCode w3_x0 ->
            Evergreen.V67.AtChat.EnterTwoFactorCode w3_x0

        Evergreen.V66.AtChat.EnterName w3_x0 ->
            Evergreen.V67.AtChat.EnterName w3_x0


migrate_NonemptyArray_NonemptyArray :
    (old_a -> new_a)
    -> Evergreen.V52.NonemptyArray.NonemptyArray old_a
    -> Evergreen.V52.NonemptyArray.NonemptyArray new_a
migrate_NonemptyArray_NonemptyArray migrate_a old =
    case old of
        Evergreen.V52.NonemptyArray.NonemptyArray w3_x0 w3_x1 ->
            Evergreen.V52.NonemptyArray.NonemptyArray (migrate_a w3_x0) (Array.map migrate_a w3_x1)


migrate_Ui_ElementCompact : Evergreen.V66.Ui.ElementCompact -> Evergreen.V67.Ui.ElementCompact
migrate_Ui_ElementCompact old =
    case old of
        Evergreen.V66.Ui.CompactTextInput w3_x0 ->
            Evergreen.V67.Ui.CompactTextInput w3_x0

        Evergreen.V66.Ui.CompactTextInputMultiline w3_x0 ->
            Evergreen.V67.Ui.CompactEmpty

        Evergreen.V66.Ui.CompactCodeEditor w3_x0 ->
            Evergreen.V67.Ui.CompactCodeEditor w3_x0

        Evergreen.V66.Ui.CompactText w3_x0 ->
            Evergreen.V67.Ui.CompactText w3_x0

        Evergreen.V66.Ui.CompactButton w3_x0 w3_x1 ->
            Evergreen.V67.Ui.CompactButton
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

        Evergreen.V66.Ui.CompactRow w3_x0 w3_x1 ->
            Evergreen.V67.Ui.CompactRow (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V66.Ui.CompactColumn w3_x0 w3_x1 ->
            Evergreen.V67.Ui.CompactColumn (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V66.Ui.CompactSingle w3_x0 w3_x1 ->
            Evergreen.V67.Ui.CompactSingle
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

        Evergreen.V66.Ui.CompactInFront w3_x0 w3_x1 ->
            Evergreen.V67.Ui.CompactInFront
                w3_x0
                (List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Ui_NodeId w3_t2_1 )) w3_x1)

        Evergreen.V66.Ui.CompactQuads w3_x0 ->
            Evergreen.V67.Ui.CompactQuads w3_x0

        Evergreen.V66.Ui.CompactPicture w3_x0 ->
            Evergreen.V67.Ui.CompactPicture w3_x0

        Evergreen.V66.Ui.CompactEmpty ->
            Evergreen.V67.Ui.CompactEmpty

        Evergreen.V66.Ui.CompactViewport w3_x0 w3_x1 ->
            Evergreen.V67.Ui.CompactViewport
                ((\w3_r1 ->
                    { state = migrate_Ui_ViewportModel w3_r1.state
                    , viewportHeight = Quantity.unsafe (Quantity.unwrap w3_r1.viewportHeight)
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)


migrate_Ui_Frame : Evergreen.V66.Ui.Frame -> Evergreen.V67.Ui.Frame
migrate_Ui_Frame old =
    { time = old.time
    , uiScale = old.uiScale
    , root = migrate_Ui_NodeId old.root
    }


migrate_PictureZoom_Leaving : Evergreen.V66.PictureZoom.Leaving -> Evergreen.V67.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V66.PictureZoom.Placement -> Evergreen.V67.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V66.PictureZoom.State -> Evergreen.V67.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V66.PictureZoom.Fetching w3_x0 ->
            Evergreen.V67.PictureZoom.Fetching w3_x0

        Evergreen.V66.PictureZoom.Decoding w3_x0 ->
            Evergreen.V67.PictureZoom.Decoding w3_x0

        Evergreen.V66.PictureZoom.Shown w3_x0 ->
            Evergreen.V67.PictureZoom.Shown w3_x0

        Evergreen.V66.PictureZoom.Failed ->
            Evergreen.V67.PictureZoom.Failed


migrate_Ui_ElementState : Evergreen.V66.Ui.ElementState -> Evergreen.V67.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V66.Ui.TextInputState w3_x0 ->
            Evergreen.V67.Ui.TextInputState w3_x0

        Evergreen.V66.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V67.Ui.TextInputMultilineState (migrate_TextInputMultiline_Model w3_x0)

        Evergreen.V66.Ui.CodeEditorState w3_x0 ->
            Evergreen.V67.Ui.CodeEditorState w3_x0

        Evergreen.V66.Ui.ViewportState w3_x0 ->
            Evergreen.V67.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V66.Ui.ButtonState w3_x0 ->
            Evergreen.V67.Ui.ButtonState (migrate_Ui_ButtonPress w3_x0)


migrate_AtChat_CallPeers : Evergreen.V66.AtChat.CallPeers -> Evergreen.V67.AtChat.CallPeers
migrate_AtChat_CallPeers old =
    old


migrate_TextInputMultiline_Model : Evergreen.V66.TextInputMultiline.Model -> Evergreen.V67.TextInputMultiline.Model
migrate_TextInputMultiline_Model old =
    { input = old.input
    , offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , goalX = old.goalX
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_Ui_ButtonPress : Evergreen.V66.Ui.ButtonPress -> Evergreen.V67.Ui.ButtonPress
migrate_Ui_ButtonPress old =
    { buttonDown = old.buttonDown
    }


migrate_Ui_NodeId : Evergreen.V66.Ui.NodeId -> Evergreen.V67.Ui.NodeId
migrate_Ui_NodeId old =
    old


migrate_Ui_Padding : Evergreen.V66.Ui.Padding -> Evergreen.V67.Ui.Padding
migrate_Ui_Padding old =
    { top = old.top
    , bottom = old.bottom
    , left = old.left
    , right = old.right
    }


migrate_Ui_RowColumn : Evergreen.V66.Ui.RowColumn -> Evergreen.V67.Ui.RowColumn
migrate_Ui_RowColumn old =
    { gap = old.gap
    , cachedSize = old.cachedSize
    }


migrate_Ui_Style : Evergreen.V66.Ui.Style -> Evergreen.V67.Ui.Style
migrate_Ui_Style old =
    case old of
        Evergreen.V66.Ui.NoBorderOrFill ->
            Evergreen.V67.Ui.NoBorderOrFill

        Evergreen.V66.Ui.BorderOnly w3_x0 ->
            Evergreen.V67.Ui.BorderOnly w3_x0

        Evergreen.V66.Ui.FillOnly w3_x0 ->
            Evergreen.V67.Ui.FillOnly w3_x0

        Evergreen.V66.Ui.BorderAndFill w3_x0 ->
            Evergreen.V67.Ui.BorderAndFill w3_x0

        Evergreen.V66.Ui.BorderFillAndDots w3_x0 ->
            Evergreen.V67.Ui.BorderFillAndDots w3_x0


migrate_Ui_ViewportModel : Evergreen.V66.Ui.ViewportModel -> Evergreen.V67.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }
