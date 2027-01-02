module Evergreen.Migrate.V66 exposing (migrate_Ui_ScreenRecording, model)

{-| How a Model saved by version 65 becomes one of version 66 (changed: AsciiCollab.Connection, AsciiCollab.Model, AtChat.Model, GameBoy.Game, GameBoy.Model, GameBoy.Playing, GameBoy.Types.UiId, Replay.Model, Replay.Types.UiId, Rules.Config.FromDeclaration, Rules.Project.Collected, Rules.Run.Collected, Sprite.FontSize, Ui.ElementCompact, Ui.ElementState, YouTube.Api.Channel, YouTube.Api.Info, YouTube.Api.Video, YouTube.Model, YouTube.Page, YouTube.Player.Player, YouTube.Types.UiId, YouTube.Vimeo.Config; new: AsciiCollab.TextCursor, AtChat.Decrypted, GameBoy.SaveState, GameBoy.StateNotice, Replay.Types.Spot, Rules.AllConstructors.FromDeclaration, Rules.AllConstructors.Listed, Rules.Config.FromHeader, Rules.Local.Problem, Rules.ModuleHeaders.FromDeclaration, Rules.ModuleHeaders.Header, Rules.UnusedCode.FromDeclaration, Rules.UnusedCode.Header, Rules.UnusedCode.Kind, Rules.UnusedCode.Problem, Rules.UnusedExports.FromDeclaration, Rules.UnusedExports.Header, Rules.UnusedExports.Uses, Ui.ButtonPress, YouTube.Types.ChannelId, YouTube.Types.VideoId; gone: AsciiCollab.Cursor.Cursor, Button.Model, Rules.Config.FromImports, YouTube.ChannelId.ChannelId, YouTube.VideoId.VideoId).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V66.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 66 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V59.Aac, Evergreen.V64.About.Types, Evergreen.V60.AppList, Evergreen.V64.AsciiCollab.LocalGrid, Evergreen.V64.AsciiCollab.Types, Evergreen.V59.AtChat.BackendMsgLog, Evergreen.V65.AtChat.Call, Evergreen.V59.AtChat.ChannelDescription, Evergreen.V59.AtChat.ChannelName, Evergreen.V59.AtChat.CssPixels, Evergreen.V64.AtChat.CustomEmoji, Evergreen.V59.AtChat.Discord, Evergreen.V59.AtChat.DiscordUserData, Evergreen.V65.AtChat.DmChannel, Evergreen.V65.AtChat.DmChannelId, Evergreen.V65.AtChat.Drawing, Evergreen.V59.AtChat.Effect.Http, Evergreen.V59.AtChat.Effect.Lamdera, Evergreen.V59.AtChat.Effect.Time, Evergreen.V59.AtChat.Effect.Websocket, Evergreen.V59.AtChat.EmailAddress, Evergreen.V64.AtChat.Embed, Evergreen.V65.AtChat.Emoji, Evergreen.V59.AtChat.Encryption, Evergreen.V59.AtChat.FileName, Evergreen.V64.AtChat.FileStatus, Evergreen.V65.AtChat.Game, Evergreen.V65.AtChat.Go, Evergreen.V59.AtChat.GuildName, Evergreen.V65.AtChat.Id, Evergreen.V59.AtChat.IdArray, Evergreen.V65.AtChat.LinkedAndOtherDiscordUsers, Evergreen.V59.AtChat.Local, Evergreen.V65.AtChat.LocalState, Evergreen.V65.AtChat.Log, Evergreen.V59.AtChat.MembersAndOwner, Evergreen.V65.AtChat.Message, Evergreen.V65.AtChat.MessageArray, Evergreen.V65.AtChat.MuteSettings, Evergreen.V65.AtChat.Pages.Admin, Evergreen.V65.AtChat.Pagination, Evergreen.V65.AtChat.PeerToPeer, Evergreen.V59.AtChat.PersonName, Evergreen.V59.AtChat.Ports, Evergreen.V59.AtChat.Postmark, Evergreen.V65.AtChat.Protocol, Evergreen.V59.AtChat.Range, Evergreen.V65.AtChat.RichText, Evergreen.V59.AtChat.SafeFloat, Evergreen.V59.AtChat.SecretId, Evergreen.V59.AtChat.SessionIdHash, Evergreen.V65.AtChat.SetViewing, Evergreen.V65.AtChat.SheepGame, Evergreen.V59.AtChat.Slack, Evergreen.V64.AtChat.Sticker, Evergreen.V65.AtChat.TextEditor, Evergreen.V65.AtChat.Thread, Evergreen.V59.AtChat.TimeInMinutes, Evergreen.V65.AtChat.ToBackendLog, Evergreen.V64.AtChat.Types, Evergreen.V59.AtChat.UInt64, Evergreen.V59.AtChat.Url, Evergreen.V65.AtChat.User, Evergreen.V59.AtChat.UserAgent, Evergreen.V59.AtChat.UserColor, Evergreen.V65.AtChat.UserSession, Evergreen.V65.AtChat.VisibleMessages, Evergreen.V65.AtChat.WordSpellingGame, Evergreen.V59.AtChat.X25519, Evergreen.V63.Atlas, Evergreen.V63.Audio, Evergreen.V63.Audio.SourceId, Evergreen.V63.AudioFile, Evergreen.V64.Blogs, Evergreen.V63.Blogs.PostId, Evergreen.V64.Blogs.Types, Evergreen.V64.Bluesky, Evergreen.V63.Bluesky.Api, Evergreen.V63.Bluesky.Did, Evergreen.V63.Bluesky.PostUri, Evergreen.V64.Bluesky.Types, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V64.Calculator, Evergreen.V64.Calculator.Types, Evergreen.V63.Calendar, Evergreen.V61.Calendar.ICal, Evergreen.V63.Calendar.LinkId, Evergreen.V64.Calendar.Types, Evergreen.V61.Calendar.Zone, Evergreen.V64.Chess, Evergreen.V63.Chess.Api, Evergreen.V64.Chess.Board, Evergreen.V59.Chess.Bot, Evergreen.V63.Chess.Computer, Evergreen.V63.Chess.GameId, Evergreen.V63.Chess.History, Evergreen.V59.Chess.Rules, Evergreen.V59.Chess.Sounds, Evergreen.V59.Chess.Stream, Evergreen.V64.Chess.Types, Evergreen.V63.Chess.UserId, Evergreen.V34.Code.Annotate, Evergreen.V60.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V60.Code.Module, Evergreen.V63.Code.StashId, Evergreen.V64.Code.Types, Evergreen.V60.Code.Undo, Evergreen.V60.CodeEditor.Declarations, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V60.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V60.Compiler.Parse.Declaration, Evergreen.V60.Compiler.Parse.Module, Evergreen.V64.Coord, Evergreen.V29.Data.Map, Evergreen.V64.DebugInfo.Types, Evergreen.V64.Display, Evergreen.V53.Drawing, Evergreen.V64.Editor.Types, Evergreen.V63.Effect, Evergreen.V56.Elmboy, Evergreen.V64.Email, Evergreen.V63.Email.Imap, Evergreen.V64.Email.Types, Evergreen.V63.Email.Uid, Evergreen.V56.Emoji, Evergreen.V64.FilePicker.Types, Evergreen.V57.GameBoy.Catalogue, Evergreen.V59.Generated.PackageSources, Evergreen.V63.Git.CommitHash, Evergreen.V64.Git.Types, Evergreen.V64.HackerNews, Evergreen.V64.HackerNews.Types, Evergreen.V46.HostMessage, Evergreen.V64.Image, Evergreen.V65.ImageCache, Evergreen.V60.Inspect, Evergreen.V65.Install, Evergreen.V65.Install.Types, Evergreen.V65.Interpreter.Shims, Evergreen.V60.Interpreter.Syntax, Evergreen.V57.Layout, Evergreen.V64.LiveVideo, Evergreen.V64.MediaViewer.Types, Evergreen.V64.MediaViewer.Videos, Evergreen.V65.Microphone, Evergreen.V64.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V64.MidiViewer.Types, Evergreen.V57.ModelViewer, Evergreen.V64.ModelViewer.Types, Evergreen.V56.Mp3, Evergreen.V61.Mp4, Evergreen.V61.MsgHistory, Evergreen.V63.Music, Evergreen.V56.Music.Archive, Evergreen.V63.Music.SongId, Evergreen.V64.Music.Types, Evergreen.V64.Network, Evergreen.V29.Network.Ipv4, Evergreen.V64.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V64.News.Types, Evergreen.V59.Nonempty, Evergreen.V52.NonemptyArray, Evergreen.V59.NonemptyDict, Evergreen.V59.NonemptySet, Evergreen.V59.NonemptyString, Evergreen.V58.Notifications, Evergreen.V59.OneOrGreater, Evergreen.V62.Opus, Evergreen.V64.Opus.Encoder, Evergreen.V64.Paint, Evergreen.V64.Paint.Types, Evergreen.V56.PictureInfo, Evergreen.V64.Reddit, Evergreen.V64.Reddit.Api, Evergreen.V63.Reddit.CommentId, Evergreen.V63.Reddit.PostId, Evergreen.V64.Reddit.Types, Evergreen.V60.Rules.Ast, Evergreen.V62.Rules.Halts, Evergreen.V62.Rules.Halts.SizeChange, Evergreen.V60.Rules.OnlyOwnUiIds, Evergreen.V60.Rules.QualifiedImports, Evergreen.V64.SavedPictures, Evergreen.V56.Scroll, Evergreen.V57.SoundVolume, Evergreen.V58.SourceCode, Evergreen.V56.Spreadsheet, Evergreen.V64.Spreadsheet.Types, Evergreen.V58.Sprites, Evergreen.V56.StartupSound, Evergreen.V64.Streamed, Evergreen.V63.Syncthing, Evergreen.V63.Syncthing.DeviceId, Evergreen.V63.Syncthing.FolderId, Evergreen.V56.Syncthing.Protobuf, Evergreen.V63.Syncthing.Protocol, Evergreen.V64.Syncthing.Types, Evergreen.V57.TicTacToe, Evergreen.V64.TicTacToe.Types, Evergreen.V60.TypeCheck.Changes, Evergreen.V54.Units, Evergreen.V64.VectorEditor, Evergreen.V49.VectorEditor.Fill, Evergreen.V64.VectorEditor.Types, Evergreen.V64.VideoFile, Evergreen.V64.VideoFile.FileId, Evergreen.V64.VideoStream, Evergreen.V61.Vorbis, Evergreen.V63.Weather, Evergreen.V64.Weather.Types, Evergreen.V64.WebViewer, Evergreen.V64.WebViewer.Picture, Evergreen.V64.WebViewer.Types, Evergreen.V64.Wikipedia, Evergreen.V56.Wikipedia.Api, Evergreen.V64.Wikipedia.Types, Evergreen.V64.WorldMap, Evergreen.V59.WorldMap.Api, Evergreen.V64.WorldMap.Types, Evergreen.V61.Xm, Evergreen.V63.YouTube.Bilibili, Evergreen.V62.YouTube.Subtitles.
A function of version 66 can still be called as `Evergreen.V66.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Dict
import Evergreen.V29.ElmSyntax
import Evergreen.V52.NonemptyArray
import Evergreen.V60.CodeEditor.Document
import Evergreen.V60.Rules.Project
import Evergreen.V62.Rules.Config
import Evergreen.V62.Rules.Run
import Evergreen.V62.TypeCheck
import Evergreen.V62.TypeCheck.Run
import Evergreen.V62.TypeCheck.Saved
import Evergreen.V62.Workers
import Evergreen.V63.YouTube.ChannelId
import Evergreen.V63.YouTube.VideoId
import Evergreen.V63.YouTube.Vimeo
import Evergreen.V64.AsciiCollab
import Evergreen.V64.Code
import Evergreen.V64.CodeEditor
import Evergreen.V64.GameBoy
import Evergreen.V64.GameBoy.Types
import Evergreen.V64.MediaViewer
import Evergreen.V64.Replay
import Evergreen.V64.Replay.Stepper
import Evergreen.V64.Replay.Types
import Evergreen.V64.Sprite
import Evergreen.V64.TextInput
import Evergreen.V64.TextInputMultiline
import Evergreen.V64.Ui
import Evergreen.V64.YouTube
import Evergreen.V64.YouTube.Api
import Evergreen.V64.YouTube.Player
import Evergreen.V64.YouTube.Types
import Evergreen.V65.AtChat
import Evergreen.V65.FilePicker
import Evergreen.V65.Main
import Evergreen.V65.PictureZoom
import Evergreen.V65.UiId
import Evergreen.V66.AsciiCollab
import Evergreen.V66.AtChat
import Evergreen.V66.Code
import Evergreen.V66.CodeEditor
import Evergreen.V66.CodeEditor.Document
import Evergreen.V66.ElmSyntax
import Evergreen.V66.FilePicker
import Evergreen.V66.GameBoy
import Evergreen.V66.GameBoy.Types
import Evergreen.V66.Main
import Evergreen.V66.MediaViewer
import Evergreen.V66.PictureZoom
import Evergreen.V66.Replay
import Evergreen.V66.Replay.Stepper
import Evergreen.V66.Replay.Types
import Evergreen.V66.Rules.Config
import Evergreen.V66.Rules.Project
import Evergreen.V66.Rules.Run
import Evergreen.V66.Sprite
import Evergreen.V66.TextInput
import Evergreen.V66.TextInputMultiline
import Evergreen.V66.TypeCheck
import Evergreen.V66.TypeCheck.Run
import Evergreen.V66.TypeCheck.Saved
import Evergreen.V66.Ui
import Evergreen.V66.UiId
import Evergreen.V66.Workers
import Evergreen.V66.YouTube
import Evergreen.V66.YouTube.Api
import Evergreen.V66.YouTube.Player
import Evergreen.V66.YouTube.Types
import Evergreen.V66.YouTube.Vimeo
import Interned
import LargeData
import Quantity
import SeqDict


model : Evergreen.V65.Main.Model -> Evergreen.V66.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V65.Main.Model -> Evergreen.V66.Main.Model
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
    , typeCheck = migrate_TypeCheck_TypeCheckCache old.typeCheck
    , typeCheckSaved = Maybe.map migrate_TypeCheck_Saved_Saved old.typeCheckSaved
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
    , asciiCollab = migrate_AsciiCollab_Model old.asciiCollab
    , calculator = old.calculator
    , ticTacToe = old.ticTacToe
    , paint = old.paint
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
    , gameBoy = migrate_GameBoy_Model old.gameBoy
    , worldMap = old.worldMap
    , wikipedia = old.wikipedia
    , music = old.music
    , spreadsheet = old.spreadsheet
    , syncthing = old.syncthing
    , atChat = migrate_AtChat_Model old.atChat
    , replay = migrate_Replay_Model old.replay
    , msgHistory = old.msgHistory
    , calendar = old.calendar
    , youTube = migrate_YouTube_Model old.youTube
    }


migrate_AsciiCollab_Model : Evergreen.V64.AsciiCollab.Model -> Evergreen.V66.AsciiCollab.Model
migrate_AsciiCollab_Model old =
    { connection = migrate_AsciiCollab_Connection old.connection
    , clientId = old.clientId
    , sessionCookie = old.sessionCookie
    , nextSeq = old.nextSeq
    , unacked = old.unacked
    , state = migrate_AsciiCollab_State old.state
    , cursor = old.cursor
    , viewPoint = old.viewPoint
    , zoom = old.zoom
    , tool = old.tool
    , leftButton = Maybe.map migrate_AsciiCollab_Press old.leftButton
    , middleButton = Maybe.map migrate_AsciiCollab_Press old.middleButton
    , lastLeftUp = old.lastLeftUp
    , hovered = migrate_AsciiCollab_Hovered old.hovered
    , contextMenu = old.contextMenu
    , highlightedAt = old.highlightedAt
    , notifyMe = migrate_AsciiCollab_NotifyMe old.notifyMe
    , pendingChanges = old.pendingChanges
    , now = old.now
    , lastUndoPoint = old.lastUndoPoint
    , lastSent = old.lastSent
    }


migrate_AtChat_Model : Evergreen.V65.AtChat.Model -> Evergreen.V66.AtChat.Model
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
    , decrypted = SeqDict.empty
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


migrate_Code_Model : Evergreen.V64.Code.Model -> Evergreen.V66.Code.Model
migrate_Code_Model old =
    { head = old.head
    , module_ = old.module_
    , saved = old.saved
    , removed = old.removed
    , stashes = old.stashes
    , nextId = old.nextId
    , program = old.program
    , asked = old.asked
    , build = old.build
    , showErrors = old.showErrors
    , committing = old.committing
    , git = old.git
    , newApp = old.newApp
    , finding = old.finding
    , findOptions = migrate_CodeEditor_Document_SearchOptions old.findOptions
    , back = old.back
    , forward = old.forward
    , lastPlace = old.lastPlace
    , moduleSearch = old.moduleSearch
    , showModules = old.showModules
    , lastShift = old.lastShift
    , lastKey = old.lastKey
    , usages = old.usages
    , actions = old.actions
    , suggestion = old.suggestion
    , histories = SeqDict.map (\_ -> migrate_CodeEditor_History) old.histories
    , shared = old.shared
    , confirmUndo = old.confirmUndo
    }


migrate_FilePicker_Model : Evergreen.V65.FilePicker.Model -> Evergreen.V66.FilePicker.Model
migrate_FilePicker_Model old =
    Maybe.map (\w3_r2 -> { for = migrate_UiId_App w3_r2.for, tab = w3_r2.tab }) old


migrate_GameBoy_Model : Evergreen.V64.GameBoy.Model -> Evergreen.V66.GameBoy.Model
migrate_GameBoy_Model old =
    { address = old.address
    , games = List.map migrate_GameBoy_Game old.games
    , playing = Maybe.map migrate_GameBoy_Playing old.playing
    , brightness = old.brightness
    , contrast = old.contrast
    , catalogue = migrate_GameBoy_Catalogue old.catalogue
    , slot = Evergreen.V66.GameBoy.Types.Slot1

    {- slot is new in version 66 -}
    , search = migrate_GameBoy_Search old.search
    , shownCount = old.shownCount
    , pictures = SeqDict.map (\_ -> migrate_GameBoy_PictureEntry) old.pictures
    , download = Maybe.map migrate_GameBoy_Download old.download
    , requestCount = old.requestCount
    , notice = migrate_GameBoy_Notice old.notice
    , removing = old.removing
    }


migrate_Main_PowerAction : Evergreen.V65.Main.PowerAction -> Evergreen.V66.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V65.Main.PowerOff ->
            Evergreen.V66.Main.PowerOff

        Evergreen.V65.Main.Restart ->
            Evergreen.V66.Main.Restart


migrate_Main_ScreenCapture : Evergreen.V65.Main.ScreenCapture -> Evergreen.V66.Main.ScreenCapture
migrate_Main_ScreenCapture old =
    case old of
        Evergreen.V65.Main.PrintScreenHeld w3_x0 ->
            Evergreen.V66.Main.PrintScreenHeld
                ((\w3_r1 ->
                    { display = w3_r1.display
                    , screenshot = migrate_Ui_Screenshot w3_r1.screenshot
                    , since = w3_r1.since
                    }
                 )
                    w3_x0
                )

        Evergreen.V65.Main.Recording w3_x0 ->
            Evergreen.V66.Main.Recording
                ((\w3_r1 -> { display = w3_r1.display, recording = migrate_Ui_ScreenRecording w3_r1.recording }) w3_x0)


migrate_MediaViewer_Item : Evergreen.V64.MediaViewer.Item -> Evergreen.V66.MediaViewer.Item
migrate_MediaViewer_Item old =
    case old of
        Evergreen.V64.MediaViewer.Recording w3_x0 ->
            Evergreen.V66.MediaViewer.Recording (LargeData.migrate w3_x0)

        Evergreen.V64.MediaViewer.SavedPicture w3_x0 ->
            Evergreen.V66.MediaViewer.SavedPicture w3_x0

        Evergreen.V64.MediaViewer.Video w3_x0 ->
            Evergreen.V66.MediaViewer.Video w3_x0


migrate_MediaViewer_Model : Evergreen.V64.MediaViewer.Model -> Evergreen.V66.MediaViewer.Model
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


migrate_PictureZoom_Model : Evergreen.V65.PictureZoom.Model -> Evergreen.V66.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_Replay_Model : Evergreen.V64.Replay.Model -> Evergreen.V66.Replay.Model
migrate_Replay_Model old =
    { isShown = old.isShown
    , selected = old.selected
    , start = migrate_Replay_Types_Start old.start
    , places = List.map migrate_Replay_Types_Place old.places
    , wanted = old.wanted
    , showRoutine = old.showRoutine
    , showList = old.showList
    , picked = Nothing

    {- picked is new in version 66 -}
    , hovered = Nothing

    {- hovered is new in version 66 -}
    , expanded = old.expanded
    , stepper = migrate_Replay_Stepper_Stepper old.stepper
    }


migrate_TypeCheck_TypeCheckCache : Evergreen.V62.TypeCheck.TypeCheckCache -> Evergreen.V66.TypeCheck.TypeCheckCache
migrate_TypeCheck_TypeCheckCache old =
    Evergreen.V66.TypeCheck.emptyCache


migrate_TypeCheck_Saved_Saved : Evergreen.V62.TypeCheck.Saved.Saved -> Evergreen.V66.TypeCheck.Saved.Saved
migrate_TypeCheck_Saved_Saved old =
    { commit = old.commit
    , modules = migrate_TypeCheck_Saved_Modules old.modules
    , results = Dict.map (\_ -> migrate_TypeCheck_Saved_Check) old.results
    }


migrate_Ui_LazyCache : Evergreen.V64.Ui.LazyCache old_id -> Evergreen.V66.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V66.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V64.Ui.Model old_id -> Evergreen.V66.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState = migrate_Ui_UiState migrate_id old.uiState
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_Ui_Source : Evergreen.V64.Ui.Source -> Evergreen.V66.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_UiId_App : Evergreen.V65.UiId.App -> Evergreen.V66.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V65.UiId.AboutApp ->
            Evergreen.V66.UiId.AboutApp

        Evergreen.V65.UiId.NewsApp ->
            Evergreen.V66.UiId.NewsApp

        Evergreen.V65.UiId.HackerNewsApp ->
            Evergreen.V66.UiId.HackerNewsApp

        Evergreen.V65.UiId.EmailApp ->
            Evergreen.V66.UiId.EmailApp

        Evergreen.V65.UiId.WebViewerApp ->
            Evergreen.V66.UiId.WebViewerApp

        Evergreen.V65.UiId.AsciiCollabApp ->
            Evergreen.V66.UiId.AsciiCollabApp

        Evergreen.V65.UiId.CalculatorApp ->
            Evergreen.V66.UiId.CalculatorApp

        Evergreen.V65.UiId.TicTacToeApp ->
            Evergreen.V66.UiId.TicTacToeApp

        Evergreen.V65.UiId.PaintApp ->
            Evergreen.V66.UiId.PaintApp

        Evergreen.V65.UiId.VectorEditorApp ->
            Evergreen.V66.UiId.VectorEditorApp

        Evergreen.V65.UiId.EditorApp ->
            Evergreen.V66.UiId.EditorApp

        Evergreen.V65.UiId.CodeApp ->
            Evergreen.V66.UiId.CodeApp

        Evergreen.V65.UiId.MediaViewerApp ->
            Evergreen.V66.UiId.MediaViewerApp

        Evergreen.V65.UiId.InstallApp ->
            Evergreen.V66.UiId.InstallApp

        Evergreen.V65.UiId.GitApp ->
            Evergreen.V66.UiId.GitApp

        Evergreen.V65.UiId.ModelViewerApp ->
            Evergreen.V66.UiId.ModelViewerApp

        Evergreen.V65.UiId.MidiViewerApp ->
            Evergreen.V66.UiId.MidiViewerApp

        Evergreen.V65.UiId.DebugApp ->
            Evergreen.V66.UiId.DebugApp

        Evergreen.V65.UiId.NetworkApp ->
            Evergreen.V66.UiId.NetworkApp

        Evergreen.V65.UiId.WeatherApp ->
            Evergreen.V66.UiId.WeatherApp

        Evergreen.V65.UiId.ChessApp ->
            Evergreen.V66.UiId.ChessApp

        Evergreen.V65.UiId.BlueskyApp ->
            Evergreen.V66.UiId.BlueskyApp

        Evergreen.V65.UiId.BlogsApp ->
            Evergreen.V66.UiId.BlogsApp

        Evergreen.V65.UiId.RedditApp ->
            Evergreen.V66.UiId.RedditApp

        Evergreen.V65.UiId.GameBoyApp ->
            Evergreen.V66.UiId.GameBoyApp

        Evergreen.V65.UiId.WorldMapApp ->
            Evergreen.V66.UiId.WorldMapApp

        Evergreen.V65.UiId.WikipediaApp ->
            Evergreen.V66.UiId.WikipediaApp

        Evergreen.V65.UiId.MusicApp ->
            Evergreen.V66.UiId.MusicApp

        Evergreen.V65.UiId.SpreadsheetApp ->
            Evergreen.V66.UiId.SpreadsheetApp

        Evergreen.V65.UiId.SyncthingApp ->
            Evergreen.V66.UiId.SyncthingApp

        Evergreen.V65.UiId.AtChatApp ->
            Evergreen.V66.UiId.AtChatApp

        Evergreen.V65.UiId.CalendarApp ->
            Evergreen.V66.UiId.CalendarApp

        Evergreen.V65.UiId.YouTubeApp ->
            Evergreen.V66.UiId.YouTubeApp


migrate_UiId_UiId : Evergreen.V65.UiId.UiId -> Evergreen.V66.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V65.UiId.DebugInfo w3_x0 ->
            Evergreen.V66.UiId.DebugInfo w3_x0

        Evergreen.V65.UiId.About w3_x0 ->
            Evergreen.V66.UiId.About w3_x0

        Evergreen.V65.UiId.Editor w3_x0 ->
            Evergreen.V66.UiId.Editor w3_x0

        Evergreen.V65.UiId.Weather w3_x0 ->
            Evergreen.V66.UiId.Weather w3_x0

        Evergreen.V65.UiId.PowerOffButton ->
            Evergreen.V66.UiId.PowerOffButton

        Evergreen.V65.UiId.RestartButton ->
            Evergreen.V66.UiId.RestartButton

        Evergreen.V65.UiId.ConfirmPowerButton ->
            Evergreen.V66.UiId.ConfirmPowerButton

        Evergreen.V65.UiId.CancelPowerButton ->
            Evergreen.V66.UiId.CancelPowerButton

        Evergreen.V65.UiId.RetryJobButton w3_x0 ->
            Evergreen.V66.UiId.RetryJobButton w3_x0

        Evergreen.V65.UiId.StopJobButton w3_x0 ->
            Evergreen.V66.UiId.StopJobButton w3_x0

        Evergreen.V65.UiId.NotificationButton w3_x0 ->
            Evergreen.V66.UiId.NotificationButton w3_x0

        Evergreen.V65.UiId.BrightnessDownButton ->
            Evergreen.V66.UiId.BrightnessDownButton

        Evergreen.V65.UiId.BrightnessUpButton ->
            Evergreen.V66.UiId.BrightnessUpButton

        Evergreen.V65.UiId.VolumeDownButton ->
            Evergreen.V66.UiId.VolumeDownButton

        Evergreen.V65.UiId.VolumeUpButton ->
            Evergreen.V66.UiId.VolumeUpButton

        Evergreen.V65.UiId.MuteButton ->
            Evergreen.V66.UiId.MuteButton

        Evergreen.V65.UiId.TestSoundButton ->
            Evergreen.V66.UiId.TestSoundButton

        Evergreen.V65.UiId.OlderSoundDriverButton ->
            Evergreen.V66.UiId.OlderSoundDriverButton

        Evergreen.V65.UiId.Network w3_x0 ->
            Evergreen.V66.UiId.Network w3_x0

        Evergreen.V65.UiId.Calculator w3_x0 ->
            Evergreen.V66.UiId.Calculator w3_x0

        Evergreen.V65.UiId.TicTacToe w3_x0 ->
            Evergreen.V66.UiId.TicTacToe w3_x0

        Evergreen.V65.UiId.Paint w3_x0 ->
            Evergreen.V66.UiId.Paint w3_x0

        Evergreen.V65.UiId.Code w3_x0 ->
            Evergreen.V66.UiId.Code w3_x0

        Evergreen.V65.UiId.News w3_x0 ->
            Evergreen.V66.UiId.News w3_x0

        Evergreen.V65.UiId.HackerNews w3_x0 ->
            Evergreen.V66.UiId.HackerNews w3_x0

        Evergreen.V65.UiId.AsciiCollab w3_x0 ->
            Evergreen.V66.UiId.AsciiCollab w3_x0

        Evergreen.V65.UiId.Email w3_x0 ->
            Evergreen.V66.UiId.Email w3_x0

        Evergreen.V65.UiId.WebViewer w3_x0 ->
            Evergreen.V66.UiId.WebViewer w3_x0

        Evergreen.V65.UiId.MediaViewer w3_x0 ->
            Evergreen.V66.UiId.MediaViewer w3_x0

        Evergreen.V65.UiId.Install w3_x0 ->
            Evergreen.V66.UiId.Install w3_x0

        Evergreen.V65.UiId.Git w3_x0 ->
            Evergreen.V66.UiId.Git w3_x0

        Evergreen.V65.UiId.ModelViewer w3_x0 ->
            Evergreen.V66.UiId.ModelViewer w3_x0

        Evergreen.V65.UiId.MidiViewer w3_x0 ->
            Evergreen.V66.UiId.MidiViewer w3_x0

        Evergreen.V65.UiId.VectorEditor w3_x0 ->
            Evergreen.V66.UiId.VectorEditor w3_x0

        Evergreen.V65.UiId.Chess w3_x0 ->
            Evergreen.V66.UiId.Chess w3_x0

        Evergreen.V65.UiId.Bluesky w3_x0 ->
            Evergreen.V66.UiId.Bluesky w3_x0

        Evergreen.V65.UiId.Blogs w3_x0 ->
            Evergreen.V66.UiId.Blogs w3_x0

        Evergreen.V65.UiId.Reddit w3_x0 ->
            Evergreen.V66.UiId.Reddit w3_x0

        Evergreen.V65.UiId.GameBoy w3_x0 ->
            Evergreen.V66.UiId.GameBoy (migrate_GameBoy_Types_UiId w3_x0)

        Evergreen.V65.UiId.WorldMap w3_x0 ->
            Evergreen.V66.UiId.WorldMap w3_x0

        Evergreen.V65.UiId.Wikipedia w3_x0 ->
            Evergreen.V66.UiId.Wikipedia w3_x0

        Evergreen.V65.UiId.Music w3_x0 ->
            Evergreen.V66.UiId.Music w3_x0

        Evergreen.V65.UiId.Spreadsheet w3_x0 ->
            Evergreen.V66.UiId.Spreadsheet w3_x0

        Evergreen.V65.UiId.Syncthing w3_x0 ->
            Evergreen.V66.UiId.Syncthing w3_x0

        Evergreen.V65.UiId.AtChat w3_x0 ->
            Evergreen.V66.UiId.AtChat w3_x0

        Evergreen.V65.UiId.Replay w3_x0 ->
            Evergreen.V66.UiId.Replay (migrate_Replay_Types_UiId w3_x0)

        Evergreen.V65.UiId.Calendar w3_x0 ->
            Evergreen.V66.UiId.Calendar w3_x0

        Evergreen.V65.UiId.SaveablePicture w3_x0 ->
            Evergreen.V66.UiId.SaveablePicture w3_x0

        Evergreen.V65.UiId.SavePictureButton w3_x0 ->
            Evergreen.V66.UiId.SavePictureButton w3_x0

        Evergreen.V65.UiId.PictureZoomOverlay ->
            Evergreen.V66.UiId.PictureZoomOverlay

        Evergreen.V65.UiId.FilePicker w3_x0 ->
            Evergreen.V66.UiId.FilePicker w3_x0

        Evergreen.V65.UiId.YouTube w3_x0 ->
            Evergreen.V66.UiId.YouTube (migrate_YouTube_Types_UiId w3_x0)

        Evergreen.V65.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V66.UiId.UiSourceMapLine w3_x0

        Evergreen.V65.UiId.Lazy w3_x0 ->
            Evergreen.V66.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V65.UiId.AppListOverlay ->
            Evergreen.V66.UiId.AppListOverlay

        Evergreen.V65.UiId.AppListStart w3_x0 ->
            Evergreen.V66.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V65.UiId.AppListPanel ->
            Evergreen.V66.UiId.AppListPanel

        Evergreen.V65.UiId.WindowCloseButton w3_x0 ->
            Evergreen.V66.UiId.WindowCloseButton (migrate_UiId_App w3_x0)

        Evergreen.V65.UiId.WindowMuteButton w3_x0 ->
            Evergreen.V66.UiId.WindowMuteButton (migrate_UiId_App w3_x0)

        Evergreen.V65.UiId.WindowVolumeSlider w3_x0 ->
            Evergreen.V66.UiId.WindowVolumeSlider (migrate_UiId_App w3_x0)

        Evergreen.V65.UiId.AppListChooseKey ->
            Evergreen.V66.UiId.AppListChooseKey

        Evergreen.V65.UiId.AppListText ->
            Evergreen.V66.UiId.AppListText


migrate_Workers_Job : Evergreen.V62.Workers.Job -> Evergreen.V66.Workers.Job
migrate_Workers_Job old =
    case old of
        Evergreen.V62.Workers.SelfTest w3_x0 ->
            Evergreen.V66.Workers.SelfTest w3_x0

        Evergreen.V62.Workers.TypeCheck w3_x0 ->
            Evergreen.V66.Workers.TypeCheck (migrate_TypeCheck_Run_Job w3_x0)

        Evergreen.V62.Workers.TypeCheckDeclarations w3_x0 ->
            Evergreen.V66.Workers.TypeCheckDeclarations (migrate_TypeCheck_Run_DeclarationsJob w3_x0)

        Evergreen.V62.Workers.TypeCheckRules w3_x0 ->
            Evergreen.V66.Workers.TypeCheckRules (migrate_TypeCheck_Run_RulesJob w3_x0)

        Evergreen.V62.Workers.DecodePicture w3_x0 w3_x1 ->
            Evergreen.V66.Workers.DecodePicture w3_x0 w3_x1

        Evergreen.V62.Workers.StudyPicture w3_x0 ->
            Evergreen.V66.Workers.StudyPicture w3_x0

        Evergreen.V62.Workers.UnlockPicture w3_x0 w3_x1 w3_x2 ->
            Evergreen.V66.Workers.UnlockPicture w3_x0 w3_x1 w3_x2

        Evergreen.V62.Workers.ShieldFile w3_x0 w3_x1 ->
            Evergreen.V66.Workers.ShieldFile w3_x0 w3_x1

        Evergreen.V62.Workers.WorkOutChessMove w3_x0 ->
            Evergreen.V66.Workers.WorkOutChessMove w3_x0


migrate_YouTube_Model : Evergreen.V64.YouTube.Model -> Evergreen.V66.YouTube.Model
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
                    ( migrate_YouTube_Types_ChannelId w3_p1_k
                    , List.map migrate_YouTube_Api_Video w3_p1_v
                    )
                )
                (SeqDict.toList old.feeds)
            )
    , feedRequests =
        SeqDict.map
            (\_ ->
                migrate_YouTube_Types_ChannelId
            )
            old.feedRequests
    , history = List.map migrate_YouTube_Watched old.history
    , filter = migrate_YouTube_Types_Filter old.filter
    , hiddenChannels =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_YouTube_Types_ChannelId w3_p1_k
                    , w3_p1_v
                    )
                )
                (SeqDict.toList old.hiddenChannels)
            )
    , nameRequests =
        SeqDict.map
            (\_ ->
                migrate_YouTube_Types_ChannelId
            )
            old.nameRequests
    , showsOptions = old.showsOptions
    , quality = old.quality
    , fillsWindow = old.fillsWindow
    , showsSubtitles = old.showsSubtitles
    , subtitles = migrate_YouTube_Subtitles old.subtitles
    , pictures =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_YouTube_Types_VideoId w3_p1_k
                    , migrate_YouTube_PictureEntry w3_p1_v
                    )
                )
                (SeqDict.toList old.pictures)
            )
    , counter = old.counter
    }


migrate_AsciiCollab_Connection : Evergreen.V64.AsciiCollab.Connection -> Evergreen.V66.AsciiCollab.Connection
migrate_AsciiCollab_Connection old =
    case old of
        Evergreen.V64.AsciiCollab.Disconnected w3_x0 ->
            Evergreen.V66.AsciiCollab.Disconnected w3_x0

        Evergreen.V64.AsciiCollab.WaitingForId ->
            Evergreen.V66.AsciiCollab.WaitingForId

        Evergreen.V64.AsciiCollab.Connecting ->
            Evergreen.V66.AsciiCollab.Connecting

        Evergreen.V64.AsciiCollab.Connected ->
            Evergreen.V66.AsciiCollab.Connected


migrate_AsciiCollab_Hovered : Evergreen.V64.AsciiCollab.Hovered -> Evergreen.V66.AsciiCollab.Hovered
migrate_AsciiCollab_Hovered old =
    case old of
        Evergreen.V64.AsciiCollab.HoveringNothing ->
            Evergreen.V66.AsciiCollab.HoveringNothing

        Evergreen.V64.AsciiCollab.HoveringGrid w3_x0 ->
            Evergreen.V66.AsciiCollab.HoveringGrid w3_x0

        Evergreen.V64.AsciiCollab.HoveringUser w3_x0 ->
            Evergreen.V66.AsciiCollab.HoveringUser w3_x0


migrate_AsciiCollab_NotifyMe : Evergreen.V64.AsciiCollab.NotifyMe -> Evergreen.V66.AsciiCollab.NotifyMe
migrate_AsciiCollab_NotifyMe old =
    case old of
        Evergreen.V64.AsciiCollab.NotShown ->
            Evergreen.V66.AsciiCollab.NotShown

        Evergreen.V64.AsciiCollab.Form w3_x0 ->
            Evergreen.V66.AsciiCollab.Form
                ((\w3_r1 ->
                    { status = migrate_AsciiCollab_SubmitStatus w3_r1.status
                    , email = w3_r1.email
                    , frequency = w3_r1.frequency
                    }
                 )
                    w3_x0
                )

        Evergreen.V64.AsciiCollab.Confirmed ->
            Evergreen.V66.AsciiCollab.Confirmed

        Evergreen.V64.AsciiCollab.SubmitFailed ->
            Evergreen.V66.AsciiCollab.SubmitFailed


migrate_AsciiCollab_Press : Evergreen.V64.AsciiCollab.Press -> Evergreen.V66.AsciiCollab.Press
migrate_AsciiCollab_Press old =
    { start = old.start
    , startCharacter = old.startCharacter
    , current = old.current
    }


migrate_AsciiCollab_State : Evergreen.V64.AsciiCollab.State -> Evergreen.V66.AsciiCollab.State
migrate_AsciiCollab_State old =
    case old of
        Evergreen.V64.AsciiCollab.NotLoaded ->
            Evergreen.V66.AsciiCollab.NotLoaded

        Evergreen.V64.AsciiCollab.Loaded w3_x0 ->
            Evergreen.V66.AsciiCollab.Loaded w3_x0


migrate_AtChat_CallVideoId : Evergreen.V65.AtChat.CallVideoId -> Evergreen.V66.AtChat.CallVideoId
migrate_AtChat_CallVideoId old =
    { sender = old.sender
    , source = migrate_AtChat_CallVideoSource old.source
    }


migrate_AtChat_Connection : Evergreen.V65.AtChat.Connection -> Evergreen.V66.AtChat.Connection
migrate_AtChat_Connection old =
    case old of
        Evergreen.V65.AtChat.Disconnected w3_x0 ->
            Evergreen.V66.AtChat.Disconnected w3_x0

        Evergreen.V65.AtChat.WaitingForId ->
            Evergreen.V66.AtChat.WaitingForId

        Evergreen.V65.AtChat.Connecting ->
            Evergreen.V66.AtChat.Connecting

        Evergreen.V65.AtChat.Connected ->
            Evergreen.V66.AtChat.Connected

        Evergreen.V65.AtChat.Outdated w3_x0 ->
            Evergreen.V66.AtChat.Outdated w3_x0


migrate_AtChat_MicrophoneState : Evergreen.V65.AtChat.MicrophoneState -> Evergreen.V66.AtChat.MicrophoneState
migrate_AtChat_MicrophoneState old =
    case old of
        Evergreen.V65.AtChat.MicrophoneOff w3_x0 ->
            Evergreen.V66.AtChat.MicrophoneOff w3_x0

        Evergreen.V65.AtChat.MicrophoneOn w3_x0 ->
            Evergreen.V66.AtChat.MicrophoneOn w3_x0


migrate_AtChat_PictureState : Evergreen.V65.AtChat.PictureState -> Evergreen.V66.AtChat.PictureState
migrate_AtChat_PictureState old =
    case old of
        Evergreen.V65.AtChat.PictureLoading ->
            Evergreen.V66.AtChat.PictureLoading

        Evergreen.V65.AtChat.PictureLoaded w3_x0 ->
            Evergreen.V66.AtChat.PictureLoaded w3_x0

        Evergreen.V65.AtChat.PictureFailed ->
            Evergreen.V66.AtChat.PictureFailed


migrate_AtChat_State : Evergreen.V65.AtChat.State -> Evergreen.V66.AtChat.State
migrate_AtChat_State old =
    case old of
        Evergreen.V65.AtChat.CheckingLogin ->
            Evergreen.V66.AtChat.CheckingLogin

        Evergreen.V65.AtChat.LoginForm w3_x0 ->
            Evergreen.V66.AtChat.LoginForm (migrate_AtChat_LoginStep w3_x0)

        Evergreen.V65.AtChat.LoggedIn w3_x0 ->
            Evergreen.V66.AtChat.LoggedIn (migrate_AtChat_LoggedInData w3_x0)


migrate_CodeEditor_History : Evergreen.V64.CodeEditor.History -> Evergreen.V66.CodeEditor.History
migrate_CodeEditor_History old =
    { text = old.text
    , undoHistory = List.map migrate_CodeEditor_Step old.undoHistory
    , redoHistory = List.map migrate_CodeEditor_Step old.redoHistory
    , revision = old.revision
    , nextRevision = old.nextRevision
    }


migrate_CodeEditor_Document_SearchOptions :
    Evergreen.V60.CodeEditor.Document.SearchOptions
    -> Evergreen.V66.CodeEditor.Document.SearchOptions
migrate_CodeEditor_Document_SearchOptions old =
    { matchCase = old.matchCase
    , wholeWord = old.wholeWord
    }


migrate_GameBoy_Catalogue : Evergreen.V64.GameBoy.Catalogue -> Evergreen.V66.GameBoy.Catalogue
migrate_GameBoy_Catalogue old =
    case old of
        Evergreen.V64.GameBoy.NotLoaded ->
            Evergreen.V66.GameBoy.NotLoaded

        Evergreen.V64.GameBoy.LoadingPage w3_x0 w3_x1 ->
            Evergreen.V66.GameBoy.LoadingPage w3_x0 w3_x1

        Evergreen.V64.GameBoy.Loaded w3_x0 ->
            Evergreen.V66.GameBoy.Loaded w3_x0

        Evergreen.V64.GameBoy.LoadFailed w3_x0 ->
            Evergreen.V66.GameBoy.LoadFailed w3_x0


migrate_GameBoy_Download : Evergreen.V64.GameBoy.Download -> Evergreen.V66.GameBoy.Download
migrate_GameBoy_Download old =
    { number = old.number
    , title = old.title
    , address = old.address
    }


migrate_GameBoy_Game : Evergreen.V64.GameBoy.Game -> Evergreen.V66.GameBoy.Game
migrate_GameBoy_Game old =
    { title = old.title
    , address = old.address
    , rom = old.rom
    , machine = Maybe.map migrate_GameBoy_Machine old.machine
    , saveStates = SeqDict.empty

    {- saveStates is new in version 66 -}
    }


migrate_GameBoy_Notice : Evergreen.V64.GameBoy.Notice -> Evergreen.V66.GameBoy.Notice
migrate_GameBoy_Notice old =
    case old of
        Evergreen.V64.GameBoy.NoNotice ->
            Evergreen.V66.GameBoy.NoNotice

        Evergreen.V64.GameBoy.Problem w3_x0 ->
            Evergreen.V66.GameBoy.Problem w3_x0

        Evergreen.V64.GameBoy.Downloaded w3_x0 ->
            Evergreen.V66.GameBoy.Downloaded w3_x0


migrate_GameBoy_PictureEntry : Evergreen.V64.GameBoy.PictureEntry -> Evergreen.V66.GameBoy.PictureEntry
migrate_GameBoy_PictureEntry old =
    { number = old.number
    , state = migrate_GameBoy_PictureState old.state
    }


migrate_GameBoy_Playing : Evergreen.V64.GameBoy.Playing -> Evergreen.V66.GameBoy.Playing
migrate_GameBoy_Playing old =
    { game = migrate_GameBoy_Game old.game
    , machine = migrate_GameBoy_Machine old.machine
    , isPaused = old.isPaused
    , screen = Maybe.map migrate_GameBoy_Picture old.screen
    , cyclesLeft = old.cyclesLeft
    , samples = old.samples
    , sounds = List.map migrate_GameBoy_SoundChunk old.sounds
    , stateNotice = Evergreen.V66.GameBoy.NoStateNotice

    {- stateNotice is new in version 66 -}
    }


migrate_GameBoy_Search : Evergreen.V64.GameBoy.Search -> Evergreen.V66.GameBoy.Search
migrate_GameBoy_Search old =
    { title = old.title
    , author = old.author
    }


migrate_Ui_ScreenRecording : Evergreen.V64.Ui.ScreenRecording -> Evergreen.V66.Ui.ScreenRecording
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


migrate_Ui_Screenshot : Evergreen.V64.Ui.Screenshot -> Evergreen.V66.Ui.Screenshot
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


migrate_PictureZoom_Zoom : Evergreen.V65.PictureZoom.Zoom -> Evergreen.V66.PictureZoom.Zoom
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


migrate_Replay_Stepper_Stepper : Evergreen.V64.Replay.Stepper.Stepper -> Evergreen.V66.Replay.Stepper.Stepper
migrate_Replay_Stepper_Stepper old =
    Evergreen.V66.Replay.Stepper.empty


migrate_Replay_Types_Place : Evergreen.V64.Replay.Types.Place -> Evergreen.V66.Replay.Types.Place
migrate_Replay_Types_Place old =
    case old of
        Evergreen.V64.Replay.Types.CallAt w3_x0 ->
            Evergreen.V66.Replay.Types.CallAt (migrate_Replay_Types_Key w3_x0)

        Evergreen.V64.Replay.Types.InnerCall w3_x0 w3_x1 ->
            Evergreen.V66.Replay.Types.InnerCall (migrate_Replay_Types_Key w3_x0) w3_x1


migrate_Replay_Types_Start : Evergreen.V64.Replay.Types.Start -> Evergreen.V66.Replay.Types.Start
migrate_Replay_Types_Start old =
    case old of
        Evergreen.V64.Replay.Types.AtRoot w3_x0 ->
            Evergreen.V66.Replay.Types.AtRoot (migrate_Replay_Types_Root w3_x0)

        Evergreen.V64.Replay.Types.AtFoundCall w3_x0 ->
            Evergreen.V66.Replay.Types.AtFoundCall w3_x0


migrate_TypeCheck_Saved_Check : Evergreen.V62.TypeCheck.Saved.Check -> Evergreen.V66.TypeCheck.Saved.Check
migrate_TypeCheck_Saved_Check old =
    { revision = old.revision
    , problems = List.map migrate_TypeCheck_Run_Problem old.problems
    , inferred = old.inferred
    , rules = migrate_TypeCheck_Saved_RulesCheck old.rules
    }


migrate_TypeCheck_Saved_Modules : Evergreen.V62.TypeCheck.Saved.Modules -> Evergreen.V66.TypeCheck.Saved.Modules
migrate_TypeCheck_Saved_Modules old =
    { version = old.version
    , stamps = old.stamps
    , modules = Dict.map (\_ -> migrate_TypeCheck_Saved_Module) old.modules
    }


migrate_Ui_UiState : (old_id -> new_id) -> Evergreen.V64.Ui.UiState old_id -> Evergreen.V66.Ui.UiState new_id
migrate_Ui_UiState migrate_id old =
    case old of
        Evergreen.V64.Ui.UiState w3_x0 ->
            Evergreen.V66.Ui.UiState
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, migrate_Ui_ElementState w3_p1_v ))
                        (SeqDict.toList w3_x0)
                    )
                )


migrate_GameBoy_Types_UiId : Evergreen.V64.GameBoy.Types.UiId -> Evergreen.V66.GameBoy.Types.UiId
migrate_GameBoy_Types_UiId old =
    case old of
        Evergreen.V64.GameBoy.Types.AddressInput ->
            Evergreen.V66.GameBoy.Types.AddressInput

        Evergreen.V64.GameBoy.Types.DownloadAddressButton ->
            Evergreen.V66.GameBoy.Types.DownloadAddressButton

        Evergreen.V64.GameBoy.Types.PlayButton w3_x0 ->
            Evergreen.V66.GameBoy.Types.PlayButton w3_x0

        Evergreen.V64.GameBoy.Types.RemoveButton w3_x0 ->
            Evergreen.V66.GameBoy.Types.RemoveButton w3_x0

        Evergreen.V64.GameBoy.Types.DownloadButton w3_x0 ->
            Evergreen.V66.GameBoy.Types.DownloadButton w3_x0

        Evergreen.V64.GameBoy.Types.ReloadListButton ->
            Evergreen.V66.GameBoy.Types.ReloadListButton

        Evergreen.V64.GameBoy.Types.TitleInput ->
            Evergreen.V66.GameBoy.Types.TitleInput

        Evergreen.V64.GameBoy.Types.AuthorInput ->
            Evergreen.V66.GameBoy.Types.AuthorInput

        Evergreen.V64.GameBoy.Types.ClearSearchButton ->
            Evergreen.V66.GameBoy.Types.ClearSearchButton

        Evergreen.V64.GameBoy.Types.MoreButton ->
            Evergreen.V66.GameBoy.Types.MoreButton

        Evergreen.V64.GameBoy.Types.AuthorLink ->
            Evergreen.V66.GameBoy.Types.AuthorLink

        Evergreen.V64.GameBoy.Types.GamesViewport ->
            Evergreen.V66.GameBoy.Types.GamesViewport

        Evergreen.V64.GameBoy.Types.AppFrame ->
            Evergreen.V66.GameBoy.Types.AppFrame

        Evergreen.V64.GameBoy.Types.GamesButton ->
            Evergreen.V66.GameBoy.Types.GamesButton

        Evergreen.V64.GameBoy.Types.PauseButton ->
            Evergreen.V66.GameBoy.Types.PauseButton

        Evergreen.V64.GameBoy.Types.StartOverButton ->
            Evergreen.V66.GameBoy.Types.StartOverButton

        Evergreen.V64.GameBoy.Types.Slider w3_x0 ->
            Evergreen.V66.GameBoy.Types.Slider (migrate_GameBoy_Types_Slider w3_x0)

        Evergreen.V64.GameBoy.Types.Link ->
            Evergreen.V66.GameBoy.Types.Link


migrate_Replay_Types_UiId : Evergreen.V64.Replay.Types.UiId -> Evergreen.V66.Replay.Types.UiId
migrate_Replay_Types_UiId old =
    case old of
        Evergreen.V64.Replay.Types.AppFrame ->
            Evergreen.V66.Replay.Types.AppFrame

        Evergreen.V64.Replay.Types.ModulesTab ->
            Evergreen.V66.Replay.Types.ModulesTab

        Evergreen.V64.Replay.Types.MsgsTab ->
            Evergreen.V66.Replay.Types.MsgsTab

        Evergreen.V64.Replay.Types.MsgsViewport ->
            Evergreen.V66.Replay.Types.MsgsViewport

        Evergreen.V64.Replay.Types.MsgButton w3_x0 ->
            Evergreen.V66.Replay.Types.MsgButton w3_x0

        Evergreen.V64.Replay.Types.ShowRoutineCheckbox ->
            Evergreen.V66.Replay.Types.ShowRoutineCheckbox

        Evergreen.V64.Replay.Types.RecordButton ->
            Evergreen.V66.Replay.Types.RecordButton

        Evergreen.V64.Replay.Types.BackToEditingButton ->
            Evergreen.V66.Replay.Types.BackToEditingButton

        Evergreen.V64.Replay.Types.EditFunctionButton ->
            Evergreen.V66.Replay.Types.EditFunctionButton

        Evergreen.V64.Replay.Types.StartButton w3_x0 ->
            Evergreen.V66.Replay.Types.StartButton (migrate_Replay_Types_Start w3_x0)

        Evergreen.V64.Replay.Types.FoundCallsButton ->
            Evergreen.V66.Replay.Types.FoundCallsButton

        Evergreen.V64.Replay.Types.FoundCallsViewport ->
            Evergreen.V66.Replay.Types.FoundCallsViewport

        Evergreen.V64.Replay.Types.FoundCallButton w3_x0 w3_x1 ->
            Evergreen.V66.Replay.Types.FoundCallButton w3_x0 w3_x1

        Evergreen.V64.Replay.Types.LevelButton w3_x0 ->
            Evergreen.V66.Replay.Types.LevelButton w3_x0

        Evergreen.V64.Replay.Types.CodeViewport ->
            Evergreen.V66.Replay.Types.CodeViewport

        Evergreen.V64.Replay.Types.PlaceButton w3_x0 ->
            Evergreen.V66.Replay.Types.PlaceButton (migrate_Replay_Types_Place w3_x0)

        Evergreen.V64.Replay.Types.LineButton w3_x0 ->
            Evergreen.V66.Replay.Types.CodeViewport

        {- LineButton is gone in version 66 -}
        Evergreen.V64.Replay.Types.ValuesViewport ->
            Evergreen.V66.Replay.Types.ValuesViewport

        Evergreen.V64.Replay.Types.ValueButton w3_x0 ->
            Evergreen.V66.Replay.Types.ValueButton w3_x0


migrate_UiId_LazyKey : Evergreen.V65.UiId.LazyKey -> Evergreen.V66.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V65.UiId.Restored ->
            Evergreen.V66.UiId.Restored


migrate_YouTube_Types_UiId : Evergreen.V64.YouTube.Types.UiId -> Evergreen.V66.YouTube.Types.UiId
migrate_YouTube_Types_UiId old =
    case old of
        Evergreen.V64.YouTube.Types.AppFrame ->
            Evergreen.V66.YouTube.Types.AppFrame

        Evergreen.V64.YouTube.Types.SearchInput ->
            Evergreen.V66.YouTube.Types.SearchInput

        Evergreen.V64.YouTube.Types.SearchButton ->
            Evergreen.V66.YouTube.Types.SearchButton

        Evergreen.V64.YouTube.Types.SearchBilibiliButton ->
            Evergreen.V66.YouTube.Types.SearchBilibiliButton

        Evergreen.V64.YouTube.Types.BackButton ->
            Evergreen.V66.YouTube.Types.BackButton

        Evergreen.V64.YouTube.Types.ForwardButton ->
            Evergreen.V66.YouTube.Types.ForwardButton

        Evergreen.V64.YouTube.Types.SubscriptionsButton ->
            Evergreen.V66.YouTube.Types.SubscriptionsButton

        Evergreen.V64.YouTube.Types.HistoryButton ->
            Evergreen.V66.YouTube.Types.HistoryButton

        Evergreen.V64.YouTube.Types.BilibiliButton ->
            Evergreen.V66.YouTube.Types.BilibiliButton

        Evergreen.V64.YouTube.Types.VimeoButton ->
            Evergreen.V66.YouTube.Types.VimeoButton

        Evergreen.V64.YouTube.Types.RefreshButton ->
            Evergreen.V66.YouTube.Types.RefreshButton

        Evergreen.V64.YouTube.Types.MoreButton ->
            Evergreen.V66.YouTube.Types.MoreButton

        Evergreen.V64.YouTube.Types.PageViewport w3_x0 ->
            Evergreen.V66.YouTube.Types.PageViewport w3_x0

        Evergreen.V64.YouTube.Types.RelatedViewport ->
            Evergreen.V66.YouTube.Types.RelatedViewport

        Evergreen.V64.YouTube.Types.ItemButton w3_x0 ->
            Evergreen.V66.YouTube.Types.ItemButton w3_x0

        Evergreen.V64.YouTube.Types.ItemChannelButton w3_x0 ->
            Evergreen.V66.YouTube.Types.ItemChannelButton w3_x0

        Evergreen.V64.YouTube.Types.ChannelButton w3_x0 ->
            Evergreen.V66.YouTube.Types.RelatedViewport

        Evergreen.V64.YouTube.Types.SubscribeButton ->
            Evergreen.V66.YouTube.Types.SubscribeButton

        Evergreen.V64.YouTube.Types.ClearHistoryButton ->
            Evergreen.V66.YouTube.Types.ClearHistoryButton

        Evergreen.V64.YouTube.Types.FilterButton w3_x0 ->
            Evergreen.V66.YouTube.Types.FilterButton (migrate_YouTube_Types_Filter w3_x0)

        Evergreen.V64.YouTube.Types.HideChannelButton w3_x0 ->
            Evergreen.V66.YouTube.Types.HideChannelButton w3_x0

        Evergreen.V64.YouTube.Types.UnhideChannelButton w3_x0 ->
            Evergreen.V66.YouTube.Types.RelatedViewport

        Evergreen.V64.YouTube.Types.OptionsButton ->
            Evergreen.V66.YouTube.Types.OptionsButton

        Evergreen.V64.YouTube.Types.OptionsViewport ->
            Evergreen.V66.YouTube.Types.OptionsViewport

        Evergreen.V64.YouTube.Types.Picture ->
            Evergreen.V66.YouTube.Types.Picture

        Evergreen.V64.YouTube.Types.PlayButton ->
            Evergreen.V66.YouTube.Types.PlayButton

        Evergreen.V64.YouTube.Types.SeekBar ->
            Evergreen.V66.YouTube.Types.SeekBar

        Evergreen.V64.YouTube.Types.MuteButton ->
            Evergreen.V66.YouTube.Types.MuteButton

        Evergreen.V64.YouTube.Types.VolumeSlider ->
            Evergreen.V66.YouTube.Types.VolumeSlider

        Evergreen.V64.YouTube.Types.WideButton ->
            Evergreen.V66.YouTube.Types.WideButton

        Evergreen.V64.YouTube.Types.SubtitlesButton ->
            Evergreen.V66.YouTube.Types.SubtitlesButton

        Evergreen.V64.YouTube.Types.QualityButton w3_x0 ->
            Evergreen.V66.YouTube.Types.QualityButton w3_x0

        Evergreen.V64.YouTube.Types.TryAgainButton ->
            Evergreen.V66.YouTube.Types.TryAgainButton

        Evergreen.V64.YouTube.Types.TextLink ->
            Evergreen.V66.YouTube.Types.TextLink


migrate_TypeCheck_Run_DeclarationsJob :
    Evergreen.V62.TypeCheck.Run.DeclarationsJob
    -> Evergreen.V66.TypeCheck.Run.DeclarationsJob
migrate_TypeCheck_Run_DeclarationsJob old =
    { text = old.text
    , imports = old.imports
    , names = old.names
    }


migrate_TypeCheck_Run_Job : Evergreen.V62.TypeCheck.Run.Job -> Evergreen.V66.TypeCheck.Run.Job
migrate_TypeCheck_Run_Job old =
    { text = old.text
    , imports = old.imports
    , fields = old.fields
    }


migrate_TypeCheck_Run_RulesJob : Evergreen.V62.TypeCheck.Run.RulesJob -> Evergreen.V66.TypeCheck.Run.RulesJob
migrate_TypeCheck_Run_RulesJob old =
    { collected = []
    , shown = old.shown
    }


migrate_YouTube_PictureEntry : Evergreen.V64.YouTube.PictureEntry -> Evergreen.V66.YouTube.PictureEntry
migrate_YouTube_PictureEntry old =
    { number = old.number
    , state = migrate_YouTube_PictureState old.state
    }


migrate_YouTube_Subtitles : Evergreen.V64.YouTube.Subtitles -> Evergreen.V66.YouTube.Subtitles
migrate_YouTube_Subtitles old =
    case old of
        Evergreen.V64.YouTube.NotAsked ->
            Evergreen.V66.YouTube.NotAsked

        Evergreen.V64.YouTube.WaitingForSubtitles w3_x0 ->
            Evergreen.V66.YouTube.WaitingForSubtitles w3_x0

        Evergreen.V64.YouTube.GotSubtitles w3_x0 ->
            Evergreen.V66.YouTube.GotSubtitles w3_x0

        Evergreen.V64.YouTube.SubtitlesFailed w3_x0 ->
            Evergreen.V66.YouTube.SubtitlesFailed w3_x0


migrate_YouTube_Visit : Evergreen.V64.YouTube.Visit -> Evergreen.V66.YouTube.Visit
migrate_YouTube_Visit old =
    { number = old.number
    , page = migrate_YouTube_Page old.page
    , channel = Maybe.map migrate_YouTube_Api_Channel old.channel
    , items = List.map migrate_YouTube_Api_Item old.items
    , more = old.more
    , waiting = migrate_YouTube_Waiting old.waiting
    , error = old.error
    }


migrate_YouTube_Watched : Evergreen.V64.YouTube.Watched -> Evergreen.V66.YouTube.Watched
migrate_YouTube_Watched old =
    { video = migrate_YouTube_Api_Video old.video
    , position = old.position
    }


migrate_YouTube_Api_Channel : Evergreen.V64.YouTube.Api.Channel -> Evergreen.V66.YouTube.Api.Channel
migrate_YouTube_Api_Channel old =
    { id = migrate_YouTube_Types_ChannelId old.id

    {- was Evergreen.V63.YouTube.ChannelId.ChannelId, is YouTube.Types.ChannelId -}
    , name = old.name
    , about = old.about
    }


migrate_YouTube_Api_Video : Evergreen.V64.YouTube.Api.Video -> Evergreen.V66.YouTube.Api.Video
migrate_YouTube_Api_Video old =
    { id = migrate_YouTube_Types_VideoId old.id

    {- was Evergreen.V63.YouTube.VideoId.VideoId, is YouTube.Types.VideoId -}
    , title = old.title
    , channel = old.channel
    , channelId = Maybe.map migrate_YouTube_Types_ChannelId old.channelId
    , thumbnail = old.thumbnail
    , length = old.length
    , views = old.views
    , age = migrate_YouTube_Api_Age old.age
    , isShort = old.isShort
    }


migrate_YouTube_Player_Player : Evergreen.V64.YouTube.Player.Player -> Evergreen.V66.YouTube.Player.Player
migrate_YouTube_Player_Player old =
    case old of
        Evergreen.V64.YouTube.Player.Player w3_x0 ->
            Evergreen.V66.YouTube.Player.Player
                ((\w3_r1 ->
                    { id = migrate_YouTube_Types_VideoId w3_r1.id

                    {- was Evergreen.V63.YouTube.VideoId.VideoId, is YouTube.Types.VideoId -}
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


migrate_YouTube_Types_Filter : Evergreen.V64.YouTube.Types.Filter -> Evergreen.V66.YouTube.Types.Filter
migrate_YouTube_Types_Filter old =
    case old of
        Evergreen.V64.YouTube.Types.AllVideos ->
            Evergreen.V66.YouTube.Types.AllVideos

        Evergreen.V64.YouTube.Types.NormalVideos ->
            Evergreen.V66.YouTube.Types.NormalVideos

        Evergreen.V64.YouTube.Types.ShortVideos ->
            Evergreen.V66.YouTube.Types.ShortVideos


migrate_AsciiCollab_SubmitStatus : Evergreen.V64.AsciiCollab.SubmitStatus -> Evergreen.V66.AsciiCollab.SubmitStatus
migrate_AsciiCollab_SubmitStatus old =
    case old of
        Evergreen.V64.AsciiCollab.Editing ->
            Evergreen.V66.AsciiCollab.Editing

        Evergreen.V64.AsciiCollab.EditingWithError ->
            Evergreen.V66.AsciiCollab.EditingWithError

        Evergreen.V64.AsciiCollab.SendingToBackend ->
            Evergreen.V66.AsciiCollab.SendingToBackend

        Evergreen.V64.AsciiCollab.WaitingOnConfirmation ->
            Evergreen.V66.AsciiCollab.WaitingOnConfirmation


migrate_AtChat_CallVideoSource : Evergreen.V65.AtChat.CallVideoSource -> Evergreen.V66.AtChat.CallVideoSource
migrate_AtChat_CallVideoSource old =
    case old of
        Evergreen.V65.AtChat.Camera ->
            Evergreen.V66.AtChat.Camera

        Evergreen.V65.AtChat.Screen ->
            Evergreen.V66.AtChat.Screen


migrate_AtChat_LoggedInData : Evergreen.V65.AtChat.LoggedInData -> Evergreen.V66.AtChat.LoggedInData
migrate_AtChat_LoggedInData old =
    { local = old.local
    , selected = old.selected
    , thread = old.thread
    , composing = migrate_AtChat_Composing old.composing
    , attachments = SeqDict.map (\_ -> migrate_AtChat_Attachment) old.attachments
    , calls = SeqDict.map (\_ -> migrate_AtChat_CallPeers) old.calls
    }


migrate_AtChat_LoginStep : Evergreen.V65.AtChat.LoginStep -> Evergreen.V66.AtChat.LoginStep
migrate_AtChat_LoginStep old =
    case old of
        Evergreen.V65.AtChat.EnterEmail w3_x0 ->
            Evergreen.V66.AtChat.EnterEmail w3_x0

        Evergreen.V65.AtChat.EnterCode w3_x0 w3_x1 ->
            Evergreen.V66.AtChat.EnterCode w3_x0 w3_x1

        Evergreen.V65.AtChat.EnterTwoFactorCode w3_x0 ->
            Evergreen.V66.AtChat.EnterTwoFactorCode w3_x0

        Evergreen.V65.AtChat.EnterName w3_x0 ->
            Evergreen.V66.AtChat.EnterName w3_x0


migrate_CodeEditor_Step : Evergreen.V64.CodeEditor.Step -> Evergreen.V66.CodeEditor.Step
migrate_CodeEditor_Step old =
    { changes = List.map migrate_CodeEditor_Change old.changes
    , before = migrate_CodeEditor_Selection old.before
    , after = migrate_CodeEditor_Selection old.after
    , revisionBefore = old.revisionBefore
    , revisionAfter = old.revisionAfter
    , time = old.time
    , shared = old.shared
    }


migrate_GameBoy_Machine : Evergreen.V64.GameBoy.Machine -> Evergreen.V66.GameBoy.Machine
migrate_GameBoy_Machine old =
    old


migrate_GameBoy_PictureState : Evergreen.V64.GameBoy.PictureState -> Evergreen.V66.GameBoy.PictureState
migrate_GameBoy_PictureState old =
    case old of
        Evergreen.V64.GameBoy.PictureLoading ->
            Evergreen.V66.GameBoy.PictureLoading

        Evergreen.V64.GameBoy.PictureLoaded w3_x0 ->
            Evergreen.V66.GameBoy.PictureLoaded w3_x0

        Evergreen.V64.GameBoy.PictureFailed ->
            Evergreen.V66.GameBoy.PictureFailed


migrate_GameBoy_Picture : Evergreen.V64.GameBoy.Picture -> Evergreen.V66.GameBoy.Picture
migrate_GameBoy_Picture old =
    { drawn = old.drawn
    , image = old.image
    }


migrate_GameBoy_SoundChunk : Evergreen.V64.GameBoy.SoundChunk -> Evergreen.V66.GameBoy.SoundChunk
migrate_GameBoy_SoundChunk old =
    { startAt = old.startAt
    , source = old.source
    }


migrate_NonemptyArray_NonemptyArray :
    (old_a -> new_a)
    -> Evergreen.V52.NonemptyArray.NonemptyArray old_a
    -> Evergreen.V52.NonemptyArray.NonemptyArray new_a
migrate_NonemptyArray_NonemptyArray migrate_a old =
    case old of
        Evergreen.V52.NonemptyArray.NonemptyArray w3_x0 w3_x1 ->
            Evergreen.V52.NonemptyArray.NonemptyArray (migrate_a w3_x0) (Array.map migrate_a w3_x1)


migrate_Ui_ElementCompact : Evergreen.V64.Ui.ElementCompact -> Evergreen.V66.Ui.ElementCompact
migrate_Ui_ElementCompact old =
    case old of
        Evergreen.V64.Ui.CompactTextInput w3_x0 ->
            Evergreen.V66.Ui.CompactTextInput
                ((\w3_r1 ->
                    { state = migrate_TextInput_Model w3_r1.state
                    , style = migrate_TextInput_Style w3_r1.style
                    , isValid = w3_r1.isValid
                    }
                 )
                    w3_x0
                )

        Evergreen.V64.Ui.CompactTextInputMultiline w3_x0 ->
            Evergreen.V66.Ui.CompactTextInputMultiline
                ((\w3_r1 ->
                    { state = migrate_TextInputMultiline_Model w3_r1.state
                    , style = migrate_TextInputMultiline_Style w3_r1.style
                    }
                 )
                    w3_x0
                )

        Evergreen.V64.Ui.CompactCodeEditor w3_x0 ->
            Evergreen.V66.Ui.CompactCodeEditor
                ((\w3_r1 ->
                    { state = migrate_CodeEditor_Model w3_r1.state
                    , style = migrate_CodeEditor_Style w3_r1.style
                    , underlines = migrate_CodeEditor_Underlines w3_r1.underlines
                    }
                 )
                    w3_x0
                )

        Evergreen.V64.Ui.CompactText w3_x0 ->
            Evergreen.V66.Ui.CompactText
                ((\w3_r1 ->
                    { fontSize = migrate_Sprite_FontSize w3_r1.fontSize
                    , segments = List.map migrate_Sprite_Segment w3_r1.segments
                    , cachedSize = w3_r1.cachedSize
                    }
                 )
                    w3_x0
                )

        Evergreen.V64.Ui.CompactButton w3_x0 w3_x1 ->
            Evergreen.V66.Ui.CompactButton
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

        Evergreen.V64.Ui.CompactRow w3_x0 w3_x1 ->
            Evergreen.V66.Ui.CompactRow (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V64.Ui.CompactColumn w3_x0 w3_x1 ->
            Evergreen.V66.Ui.CompactColumn (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V64.Ui.CompactSingle w3_x0 w3_x1 ->
            Evergreen.V66.Ui.CompactSingle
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

        Evergreen.V64.Ui.CompactInFront w3_x0 w3_x1 ->
            Evergreen.V66.Ui.CompactInFront
                w3_x0
                (List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Ui_NodeId w3_t2_1 )) w3_x1)

        Evergreen.V64.Ui.CompactQuads w3_x0 ->
            Evergreen.V66.Ui.CompactQuads
                ((\w3_r1 -> { size = w3_r1.size, triangles = List.map migrate_Sprite_Triangle w3_r1.triangles }) w3_x0)

        Evergreen.V64.Ui.CompactPicture w3_x0 ->
            Evergreen.V66.Ui.CompactPicture
                ((\w3_r1 ->
                    { size = w3_r1.size
                    , scale = w3_r1.scale
                    , image = w3_r1.image
                    , sampling = migrate_Sprite_Sampling w3_r1.sampling
                    }
                 )
                    w3_x0
                )

        Evergreen.V64.Ui.CompactEmpty ->
            Evergreen.V66.Ui.CompactEmpty

        Evergreen.V64.Ui.CompactViewport w3_x0 w3_x1 ->
            Evergreen.V66.Ui.CompactViewport
                ((\w3_r1 ->
                    { state = migrate_Ui_ViewportModel w3_r1.state
                    , viewportHeight = Quantity.unsafe (Quantity.unwrap w3_r1.viewportHeight)
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)


migrate_Ui_Frame : Evergreen.V64.Ui.Frame -> Evergreen.V66.Ui.Frame
migrate_Ui_Frame old =
    { time = old.time
    , uiScale = old.uiScale
    , root = migrate_Ui_NodeId old.root
    }


migrate_PictureZoom_Leaving : Evergreen.V65.PictureZoom.Leaving -> Evergreen.V66.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V65.PictureZoom.Placement -> Evergreen.V66.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V65.PictureZoom.State -> Evergreen.V66.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V65.PictureZoom.Fetching w3_x0 ->
            Evergreen.V66.PictureZoom.Fetching w3_x0

        Evergreen.V65.PictureZoom.Decoding w3_x0 ->
            Evergreen.V66.PictureZoom.Decoding w3_x0

        Evergreen.V65.PictureZoom.Shown w3_x0 ->
            Evergreen.V66.PictureZoom.Shown w3_x0

        Evergreen.V65.PictureZoom.Failed ->
            Evergreen.V66.PictureZoom.Failed


migrate_Replay_Types_Key : Evergreen.V64.Replay.Types.Key -> Evergreen.V66.Replay.Types.Key
migrate_Replay_Types_Key old =
    old


migrate_Replay_Types_Root : Evergreen.V64.Replay.Types.Root -> Evergreen.V66.Replay.Types.Root
migrate_Replay_Types_Root old =
    case old of
        Evergreen.V64.Replay.Types.UpdateRoot ->
            Evergreen.V66.Replay.Types.UpdateRoot

        Evergreen.V64.Replay.Types.DrawRoot w3_x0 ->
            Evergreen.V66.Replay.Types.DrawRoot w3_x0


migrate_TypeCheck_Run_Problem : Evergreen.V62.TypeCheck.Run.Problem -> Evergreen.V66.TypeCheck.Run.Problem
migrate_TypeCheck_Run_Problem old =
    { title = old.title
    , startLine = old.startLine
    , startColumn = old.startColumn
    , endLine = old.endLine
    , endColumn = old.endColumn
    , message = old.message
    }


migrate_TypeCheck_Saved_RulesCheck :
    Evergreen.V62.TypeCheck.Saved.RulesCheck
    -> Evergreen.V66.TypeCheck.Saved.RulesCheck
migrate_TypeCheck_Saved_RulesCheck old =
    case old of
        Evergreen.V62.TypeCheck.Saved.RulesWaiting w3_x0 ->
            Evergreen.V66.TypeCheck.Saved.RulesDone Nothing

        Evergreen.V62.TypeCheck.Saved.RulesDone w3_x0 ->
            Evergreen.V66.TypeCheck.Saved.RulesDone w3_x0


migrate_TypeCheck_Saved_Module : Evergreen.V62.TypeCheck.Saved.Module -> Evergreen.V66.TypeCheck.Saved.Module
migrate_TypeCheck_Saved_Module old =
    { hash = old.hash
    , length = old.length
    , imports = old.imports
    , stamp = old.stamp
    , interface = old.interface
    , aliases = old.aliases
    , collected = Nothing
    , problems = List.map migrate_TypeCheck_Run_Problem old.problems
    }


migrate_Ui_ElementState : Evergreen.V64.Ui.ElementState -> Evergreen.V66.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V64.Ui.TextInputState w3_x0 ->
            Evergreen.V66.Ui.TextInputState (migrate_TextInput_Model w3_x0)

        Evergreen.V64.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V66.Ui.TextInputMultilineState (migrate_TextInputMultiline_Model w3_x0)

        Evergreen.V64.Ui.CodeEditorState w3_x0 ->
            Evergreen.V66.Ui.CodeEditorState (migrate_CodeEditor_Model w3_x0)

        Evergreen.V64.Ui.ViewportState w3_x0 ->
            Evergreen.V66.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V64.Ui.ButtonState w3_x0 ->
            Evergreen.V66.Ui.ButtonState w3_x0


migrate_GameBoy_Types_Slider : Evergreen.V64.GameBoy.Types.Slider -> Evergreen.V66.GameBoy.Types.Slider
migrate_GameBoy_Types_Slider old =
    case old of
        Evergreen.V64.GameBoy.Types.Brightness ->
            Evergreen.V66.GameBoy.Types.Brightness

        Evergreen.V64.GameBoy.Types.Contrast ->
            Evergreen.V66.GameBoy.Types.Contrast


migrate_YouTube_PictureState : Evergreen.V64.YouTube.PictureState -> Evergreen.V66.YouTube.PictureState
migrate_YouTube_PictureState old =
    case old of
        Evergreen.V64.YouTube.PictureLoading ->
            Evergreen.V66.YouTube.PictureLoading

        Evergreen.V64.YouTube.PictureLoaded w3_x0 ->
            Evergreen.V66.YouTube.PictureLoaded w3_x0

        Evergreen.V64.YouTube.PictureFailed ->
            Evergreen.V66.YouTube.PictureFailed


migrate_YouTube_Page : Evergreen.V64.YouTube.Page -> Evergreen.V66.YouTube.Page
migrate_YouTube_Page old =
    case old of
        Evergreen.V64.YouTube.SubscriptionsPage ->
            Evergreen.V66.YouTube.SubscriptionsPage

        Evergreen.V64.YouTube.HistoryPage ->
            Evergreen.V66.YouTube.HistoryPage

        Evergreen.V64.YouTube.ResultsPage w3_x0 ->
            Evergreen.V66.YouTube.ResultsPage w3_x0

        Evergreen.V64.YouTube.BilibiliResultsPage w3_x0 ->
            Evergreen.V66.YouTube.BilibiliResultsPage w3_x0

        Evergreen.V64.YouTube.BilibiliPage ->
            Evergreen.V66.YouTube.BilibiliPage

        Evergreen.V64.YouTube.ChannelPage w3_x0 ->
            Evergreen.V66.YouTube.BilibiliPage

        Evergreen.V64.YouTube.WatchPage w3_x0 ->
            Evergreen.V66.YouTube.WatchPage (migrate_YouTube_Api_Video w3_x0)


migrate_YouTube_Waiting : Evergreen.V64.YouTube.Waiting -> Evergreen.V66.YouTube.Waiting
migrate_YouTube_Waiting old =
    case old of
        Evergreen.V64.YouTube.NotWaiting ->
            Evergreen.V66.YouTube.NotWaiting

        Evergreen.V64.YouTube.WaitingForList w3_x0 ->
            Evergreen.V66.YouTube.WaitingForList w3_x0

        Evergreen.V64.YouTube.WaitingForMore w3_x0 ->
            Evergreen.V66.YouTube.WaitingForMore w3_x0


migrate_YouTube_Api_Item : Evergreen.V64.YouTube.Api.Item -> Evergreen.V66.YouTube.Api.Item
migrate_YouTube_Api_Item old =
    case old of
        Evergreen.V64.YouTube.Api.VideoItem w3_x0 ->
            Evergreen.V66.YouTube.Api.VideoItem (migrate_YouTube_Api_Video w3_x0)

        Evergreen.V64.YouTube.Api.ChannelItem w3_x0 ->
            Evergreen.V66.YouTube.Api.ChannelItem (migrate_YouTube_Api_Channel w3_x0)


migrate_YouTube_Api_Age : Evergreen.V64.YouTube.Api.Age -> Evergreen.V66.YouTube.Api.Age
migrate_YouTube_Api_Age old =
    case old of
        Evergreen.V64.YouTube.Api.Ago w3_x0 ->
            Evergreen.V66.YouTube.Api.Ago w3_x0

        Evergreen.V64.YouTube.Api.At w3_x0 ->
            Evergreen.V66.YouTube.Api.At w3_x0


migrate_YouTube_Api_Info : Evergreen.V64.YouTube.Api.Info -> Evergreen.V66.YouTube.Api.Info
migrate_YouTube_Api_Info old =
    { title = old.title
    , channel = old.channel
    , channelId = Nothing
    , thumbnail = old.thumbnail
    , description = old.description
    , views = old.views
    , seconds = old.seconds
    , formats = List.map migrate_YouTube_Api_Format old.formats
    , sound = migrate_YouTube_Api_Format old.sound
    }


migrate_YouTube_Player_Asking : Evergreen.V64.YouTube.Player.Asking -> Evergreen.V66.YouTube.Player.Asking
migrate_YouTube_Player_Asking old =
    case old of
        Evergreen.V64.YouTube.Player.AskedNothing ->
            Evergreen.V66.YouTube.Player.AskedNothing

        Evergreen.V64.YouTube.Player.HasVimeoConfig w3_x0 ->
            Evergreen.V66.YouTube.Player.HasVimeoConfig (migrate_YouTube_Vimeo_Config w3_x0)

        Evergreen.V64.YouTube.Player.HasBilibiliVisitor w3_x0 ->
            Evergreen.V66.YouTube.Player.HasBilibiliVisitor w3_x0

        Evergreen.V64.YouTube.Player.HasBilibiliDetails w3_x0 ->
            Evergreen.V66.YouTube.Player.HasBilibiliDetails w3_x0


migrate_YouTube_Player_Stage : Evergreen.V64.YouTube.Player.Stage -> Evergreen.V66.YouTube.Player.Stage
migrate_YouTube_Player_Stage old =
    case old of
        Evergreen.V64.YouTube.Player.Starting w3_x0 ->
            Evergreen.V66.YouTube.Player.Starting w3_x0

        Evergreen.V64.YouTube.Player.Started w3_x0 ->
            Evergreen.V66.YouTube.Player.Started w3_x0


migrate_YouTube_Player_Wanted : Evergreen.V64.YouTube.Player.Wanted -> Evergreen.V66.YouTube.Player.Wanted
migrate_YouTube_Player_Wanted old =
    case old of
        Evergreen.V64.YouTube.Player.InfoWanted ->
            Evergreen.V66.YouTube.Player.InfoWanted

        Evergreen.V64.YouTube.Player.StartWanted w3_x0 ->
            Evergreen.V66.YouTube.Player.StartWanted w3_x0

        Evergreen.V64.YouTube.Player.PieceWanted w3_x0 w3_x1 ->
            Evergreen.V66.YouTube.Player.PieceWanted w3_x0 w3_x1


migrate_AtChat_Attachment : Evergreen.V65.AtChat.Attachment -> Evergreen.V66.AtChat.Attachment
migrate_AtChat_Attachment old =
    { name = old.name
    , mimeType = old.mimeType
    , size = old.size
    , imageSize = old.imageSize
    , key = old.key
    , upload = old.upload
    , state = migrate_AtChat_UploadState old.state
    }


migrate_AtChat_CallPeers : Evergreen.V65.AtChat.CallPeers -> Evergreen.V66.AtChat.CallPeers
migrate_AtChat_CallPeers old =
    old


migrate_AtChat_Composing : Evergreen.V65.AtChat.Composing -> Evergreen.V66.AtChat.Composing
migrate_AtChat_Composing old =
    case old of
        Evergreen.V65.AtChat.NewMessage ->
            Evergreen.V66.AtChat.NewMessage

        Evergreen.V65.AtChat.ReplyingTo w3_x0 ->
            Evergreen.V66.AtChat.ReplyingTo w3_x0

        Evergreen.V65.AtChat.Editing w3_x0 ->
            Evergreen.V66.AtChat.Editing w3_x0

        Evergreen.V65.AtChat.ConfirmingDelete w3_x0 ->
            Evergreen.V66.AtChat.ConfirmingDelete w3_x0


migrate_CodeEditor_Change : Evergreen.V64.CodeEditor.Change -> Evergreen.V66.CodeEditor.Change
migrate_CodeEditor_Change old =
    { at = old.at
    , removed = old.removed
    , inserted = old.inserted
    }


migrate_CodeEditor_Selection : Evergreen.V64.CodeEditor.Selection -> Evergreen.V66.CodeEditor.Selection
migrate_CodeEditor_Selection old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    }


migrate_CodeEditor_Model : Evergreen.V64.CodeEditor.Model -> Evergreen.V66.CodeEditor.Model
migrate_CodeEditor_Model old =
    { document = migrate_CodeEditor_Document_Document old.document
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


migrate_CodeEditor_Style : Evergreen.V64.CodeEditor.Style -> Evergreen.V66.CodeEditor.Style
migrate_CodeEditor_Style old =
    { fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_CodeEditor_Underlines : Evergreen.V64.CodeEditor.Underlines -> Evergreen.V66.CodeEditor.Underlines
migrate_CodeEditor_Underlines old =
    { revision = old.revision
    , regions = old.regions
    }


migrate_Sprite_FontSize : Evergreen.V64.Sprite.FontSize -> Evergreen.V66.Sprite.FontSize
migrate_Sprite_FontSize old =
    case old of
        Evergreen.V64.Sprite.Small ->
            Evergreen.V66.Sprite.Small

        Evergreen.V64.Sprite.Big ->
            Evergreen.V66.Sprite.Big


migrate_Sprite_Sampling : Evergreen.V64.Sprite.Sampling -> Evergreen.V66.Sprite.Sampling
migrate_Sprite_Sampling old =
    case old of
        Evergreen.V64.Sprite.Nearest ->
            Evergreen.V66.Sprite.Nearest

        Evergreen.V64.Sprite.Linear ->
            Evergreen.V66.Sprite.Linear


migrate_Sprite_Segment : Evergreen.V64.Sprite.Segment -> Evergreen.V66.Sprite.Segment
migrate_Sprite_Segment old =
    { text = old.text
    , color = old.color
    , font = migrate_Sprite_Font old.font
    , decorations = List.map migrate_Sprite_Decoration old.decorations
    , link = old.link
    }


migrate_Sprite_Triangle : Evergreen.V64.Sprite.Triangle old_units -> Evergreen.V66.Sprite.Triangle new_units
migrate_Sprite_Triangle old =
    case old of
        Evergreen.V64.Sprite.Triangle w3_x0 ->
            Evergreen.V66.Sprite.Triangle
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


migrate_TextInput_Model : Evergreen.V64.TextInput.Model -> Evergreen.V66.TextInput.Model
migrate_TextInput_Model old =
    { current = migrate_TextInput_State old.current
    , undoHistory = List.map migrate_TextInput_State old.undoHistory
    , redoHistory = List.map migrate_TextInput_State old.redoHistory
    , lastClick = Maybe.map migrate_TextInput_Click old.lastClick
    }


migrate_TextInput_Style : Evergreen.V64.TextInput.Style -> Evergreen.V66.TextInput.Style
migrate_TextInput_Style old =
    { font = migrate_Sprite_Font old.font
    , fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , masked = old.masked
    }


migrate_TextInputMultiline_Model : Evergreen.V64.TextInputMultiline.Model -> Evergreen.V66.TextInputMultiline.Model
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


migrate_TextInputMultiline_Style : Evergreen.V64.TextInputMultiline.Style -> Evergreen.V66.TextInputMultiline.Style
migrate_TextInputMultiline_Style old =
    { font = migrate_Sprite_Font old.font
    , fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_Ui_NodeId : Evergreen.V64.Ui.NodeId -> Evergreen.V66.Ui.NodeId
migrate_Ui_NodeId old =
    old


migrate_Ui_Padding : Evergreen.V64.Ui.Padding -> Evergreen.V66.Ui.Padding
migrate_Ui_Padding old =
    { top = old.top
    , bottom = old.bottom
    , left = old.left
    , right = old.right
    }


migrate_Ui_RowColumn : Evergreen.V64.Ui.RowColumn -> Evergreen.V66.Ui.RowColumn
migrate_Ui_RowColumn old =
    { gap = old.gap
    , cachedSize = old.cachedSize
    }


migrate_Ui_Style : Evergreen.V64.Ui.Style -> Evergreen.V66.Ui.Style
migrate_Ui_Style old =
    case old of
        Evergreen.V64.Ui.NoBorderOrFill ->
            Evergreen.V66.Ui.NoBorderOrFill

        Evergreen.V64.Ui.BorderOnly w3_x0 ->
            Evergreen.V66.Ui.BorderOnly w3_x0

        Evergreen.V64.Ui.FillOnly w3_x0 ->
            Evergreen.V66.Ui.FillOnly w3_x0

        Evergreen.V64.Ui.BorderAndFill w3_x0 ->
            Evergreen.V66.Ui.BorderAndFill w3_x0

        Evergreen.V64.Ui.BorderFillAndDots w3_x0 ->
            Evergreen.V66.Ui.BorderFillAndDots w3_x0


migrate_Ui_ViewportModel : Evergreen.V64.Ui.ViewportModel -> Evergreen.V66.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_Rules_Config_FromDeclaration :
    Evergreen.V62.Rules.Config.FromDeclaration
    -> Evergreen.V66.Rules.Config.FromDeclaration
migrate_Rules_Config_FromDeclaration old =
    case old of
        Evergreen.V62.Rules.Config.Halts w3_x0 ->
            Evergreen.V66.Rules.Config.Halts w3_x0

        Evergreen.V62.Rules.Config.OnlyOwnUiIds w3_x0 ->
            Evergreen.V66.Rules.Config.OnlyOwnUiIds w3_x0

        Evergreen.V62.Rules.Config.QualifiedImports w3_x0 ->
            Evergreen.V66.Rules.Config.QualifiedImports w3_x0


migrate_Rules_Project_Collected :
    (old_header -> new_header)
    -> (old_declaration -> new_declaration)
    -> Evergreen.V60.Rules.Project.Collected old_header old_declaration
    -> Evergreen.V66.Rules.Project.Collected new_header new_declaration
migrate_Rules_Project_Collected migrate_header migrate_declaration old =
    { header = List.map (Maybe.map migrate_header) old.imports

    {- header is new in version 66 -}
    , declarations =
        List.map
            (\w3_r2 ->
                { name = w3_r2.name, moved = w3_r2.moved, found = List.map (Maybe.map migrate_declaration) w3_r2.found }
            )
            old.declarations
    }


migrate_YouTube_Api_Format : Evergreen.V64.YouTube.Api.Format -> Evergreen.V66.YouTube.Api.Format
migrate_YouTube_Api_Format old =
    { lines = old.lines
    , framesPerSecond = old.framesPerSecond
    , source = migrate_YouTube_Api_Source old.source
    }


migrate_YouTube_Vimeo_Config : Evergreen.V63.YouTube.Vimeo.Config -> Evergreen.V66.YouTube.Vimeo.Config
migrate_YouTube_Vimeo_Config old =
    { title = old.title
    , channel = old.channel
    , channelId = Nothing
    , thumbnail = old.thumbnail
    , seconds = old.seconds
    , playlist = old.playlist
    }


migrate_AtChat_UploadState : Evergreen.V65.AtChat.UploadState -> Evergreen.V66.AtChat.UploadState
migrate_AtChat_UploadState old =
    case old of
        Evergreen.V65.AtChat.Encrypting ->
            Evergreen.V66.AtChat.Encrypting

        Evergreen.V65.AtChat.Uploading ->
            Evergreen.V66.AtChat.Uploading

        Evergreen.V65.AtChat.Uploaded w3_x0 ->
            Evergreen.V66.AtChat.Uploaded w3_x0

        Evergreen.V65.AtChat.UploadFailed w3_x0 ->
            Evergreen.V66.AtChat.UploadFailed w3_x0


migrate_CodeEditor_Changes : Evergreen.V64.CodeEditor.Changes -> Evergreen.V66.CodeEditor.Changes
migrate_CodeEditor_Changes old =
    { revision = old.revision
    , key = old.key
    , ranges = old.ranges
    }


migrate_CodeEditor_Document_Document :
    Evergreen.V60.CodeEditor.Document.Document
    -> Evergreen.V66.CodeEditor.Document.Document
migrate_CodeEditor_Document_Document old =
    { chunks = Array.map migrate_CodeEditor_Document_Chunk old.chunks
    , length = old.length
    , lineCount = old.lineCount
    , search = migrate_CodeEditor_Document_Search old.search
    , columns = old.columns
    , declarations = old.declarations
    }


migrate_TextInput_Click : Evergreen.V64.TextInput.Click -> Evergreen.V66.TextInput.Click
migrate_TextInput_Click old =
    { time = old.time
    , clicks = old.clicks
    , index = old.index
    }


migrate_Sprite_Decoration : Evergreen.V64.Sprite.Decoration -> Evergreen.V66.Sprite.Decoration
migrate_Sprite_Decoration old =
    case old of
        Evergreen.V64.Sprite.Underline ->
            Evergreen.V66.Sprite.Underline

        Evergreen.V64.Sprite.Strikethrough ->
            Evergreen.V66.Sprite.Strikethrough


migrate_Sprite_Font : Evergreen.V64.Sprite.Font -> Evergreen.V66.Sprite.Font
migrate_Sprite_Font old =
    case old of
        Evergreen.V64.Sprite.Sans w3_x0 ->
            Evergreen.V66.Sprite.Sans (migrate_Sprite_Style w3_x0)

        Evergreen.V64.Sprite.Mono ->
            Evergreen.V66.Sprite.Mono


migrate_Sprite_Tile : Evergreen.V64.Sprite.Tile -> Evergreen.V66.Sprite.Tile
migrate_Sprite_Tile old =
    { left = old.left
    , top = old.top
    , width = old.width
    , height = old.height
    , edge = migrate_Sprite_TileEdge old.edge
    }


migrate_Sprite_UvSpace : Evergreen.V64.Sprite.UvSpace -> Evergreen.V66.Sprite.UvSpace
migrate_Sprite_UvSpace old =
    case old of
        Evergreen.V64.Sprite.AtlasPixels ->
            Evergreen.V66.Sprite.AtlasPixels

        Evergreen.V64.Sprite.InSprite w3_x0 ->
            Evergreen.V66.Sprite.InSprite w3_x0

        Evergreen.V64.Sprite.InChunk w3_x0 ->
            Evergreen.V66.Sprite.InChunk w3_x0

        Evergreen.V64.Sprite.InEmoji w3_x0 ->
            Evergreen.V66.Sprite.InEmoji w3_x0

        Evergreen.V64.Sprite.InGlyph w3_x0 ->
            Evergreen.V66.Sprite.InGlyph w3_x0

        Evergreen.V64.Sprite.InVideo w3_x0 ->
            Evergreen.V66.Sprite.InVideo
                ((\w3_r1 -> { video = w3_r1.video, time = Quantity.unsafe (Quantity.unwrap w3_r1.time) }) w3_x0)

        Evergreen.V64.Sprite.InPlacedVideo w3_x0 ->
            Evergreen.V66.Sprite.InPlacedVideo w3_x0


migrate_Sprite_Vertex : Evergreen.V64.Sprite.Vertex -> Evergreen.V66.Sprite.Vertex
migrate_Sprite_Vertex old =
    { x = old.x
    , y = old.y
    , u = old.u
    , v = old.v
    }


migrate_TextInput_State : Evergreen.V64.TextInput.State -> Evergreen.V66.TextInput.State
migrate_TextInput_State old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    , text = old.text
    }


migrate_YouTube_Api_Source : Evergreen.V64.YouTube.Api.Source -> Evergreen.V66.YouTube.Api.Source
migrate_YouTube_Api_Source old =
    case old of
        Evergreen.V64.YouTube.Api.OneFile w3_x0 ->
            Evergreen.V66.YouTube.Api.OneFile w3_x0

        Evergreen.V64.YouTube.Api.Segmented w3_x0 ->
            Evergreen.V66.YouTube.Api.Segmented w3_x0


migrate_CodeEditor_Document_Chunk : Evergreen.V60.CodeEditor.Document.Chunk -> Evergreen.V66.CodeEditor.Document.Chunk
migrate_CodeEditor_Document_Chunk old =
    { lines = Array.map migrate_CodeEditor_Document_Line old.lines
    , chars = old.chars
    , rows = old.rows
    , rowsColumns = old.rowsColumns
    , matches = old.matches
    }


migrate_CodeEditor_Document_Search :
    Evergreen.V60.CodeEditor.Document.Search
    -> Evergreen.V66.CodeEditor.Document.Search
migrate_CodeEditor_Document_Search old =
    { needle = old.needle
    , options = migrate_CodeEditor_Document_SearchOptions old.options
    }


migrate_Sprite_Style : Evergreen.V64.Sprite.Style -> Evergreen.V66.Sprite.Style
migrate_Sprite_Style old =
    case old of
        Evergreen.V64.Sprite.Regular ->
            Evergreen.V66.Sprite.Regular

        Evergreen.V64.Sprite.Bold ->
            Evergreen.V66.Sprite.Bold

        Evergreen.V64.Sprite.Italic ->
            Evergreen.V66.Sprite.Italic

        Evergreen.V64.Sprite.BoldItalic ->
            Evergreen.V66.Sprite.BoldItalic


migrate_Sprite_TileEdge : Evergreen.V64.Sprite.TileEdge -> Evergreen.V66.Sprite.TileEdge
migrate_Sprite_TileEdge old =
    case old of
        Evergreen.V64.Sprite.Repeat ->
            Evergreen.V66.Sprite.Repeat

        Evergreen.V64.Sprite.Clamp ->
            Evergreen.V66.Sprite.Clamp


migrate_CodeEditor_Document_Line : Evergreen.V60.CodeEditor.Document.Line -> Evergreen.V66.CodeEditor.Document.Line
migrate_CodeEditor_Document_Line old =
    { text = old.text
    , length = old.length
    , start = migrate_ElmSyntax_State old.start
    , matches = old.matches
    }


migrate_ElmSyntax_State : Evergreen.V29.ElmSyntax.State -> Evergreen.V66.ElmSyntax.State
migrate_ElmSyntax_State old =
    case old of
        Evergreen.V29.ElmSyntax.Normal ->
            Evergreen.V66.ElmSyntax.Normal

        Evergreen.V29.ElmSyntax.InComment w3_x0 ->
            Evergreen.V66.ElmSyntax.InComment w3_x0

        Evergreen.V29.ElmSyntax.InMultilineString ->
            Evergreen.V66.ElmSyntax.InMultilineString


migrate_YouTube_Types_ChannelId : Evergreen.V63.YouTube.ChannelId.ChannelId -> Evergreen.V66.YouTube.Types.ChannelId
migrate_YouTube_Types_ChannelId old =
    case old of
        Evergreen.V63.YouTube.ChannelId.YouTubeChannel w3_x0 ->
            Evergreen.V66.YouTube.Types.YouTubeChannel w3_x0

        Evergreen.V63.YouTube.ChannelId.VimeoChannel w3_x0 ->
            Evergreen.V66.YouTube.Types.VimeoChannel w3_x0


migrate_YouTube_Types_VideoId : Evergreen.V63.YouTube.VideoId.VideoId -> Evergreen.V66.YouTube.Types.VideoId
migrate_YouTube_Types_VideoId old =
    case old of
        Evergreen.V63.YouTube.VideoId.YouTubeVideo w3_x0 ->
            Evergreen.V66.YouTube.Types.YouTubeVideo w3_x0

        Evergreen.V63.YouTube.VideoId.VimeoVideo w3_x0 ->
            Evergreen.V66.YouTube.Types.VimeoVideo w3_x0

        Evergreen.V63.YouTube.VideoId.BilibiliVideo w3_x0 ->
            Evergreen.V66.YouTube.Types.BilibiliVideo w3_x0
