module Evergreen.Migrate.V75 exposing (model)

{-| How a Model saved by version 74 becomes one of version 75 (changed: VectorEditor.Model, VectorEditor.Types.UiId; new: VectorEditor.Types.Panel).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. Where there's a guess
after it, check that, and delete the word and its comment. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V75.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 75 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V59.Aac, Evergreen.V64.About.Types, Evergreen.V71.ActiveTime, Evergreen.V69.AsciiCollab, Evergreen.V69.AsciiCollab.LocalGrid, Evergreen.V69.AsciiCollab.Types, Evergreen.V59.AtChat.BackendMsgLog, Evergreen.V65.AtChat.Call, Evergreen.V59.AtChat.ChannelDescription, Evergreen.V59.AtChat.ChannelName, Evergreen.V59.AtChat.CssPixels, Evergreen.V64.AtChat.CustomEmoji, Evergreen.V59.AtChat.Discord, Evergreen.V59.AtChat.DiscordUserData, Evergreen.V65.AtChat.DmChannelId, Evergreen.V65.AtChat.Drawing, Evergreen.V59.AtChat.Effect.Http, Evergreen.V59.AtChat.Effect.Lamdera, Evergreen.V59.AtChat.Effect.Time, Evergreen.V59.AtChat.Effect.Websocket, Evergreen.V59.AtChat.EmailAddress, Evergreen.V64.AtChat.Embed, Evergreen.V65.AtChat.Emoji, Evergreen.V59.AtChat.Encryption, Evergreen.V59.AtChat.FileName, Evergreen.V64.AtChat.FileStatus, Evergreen.V65.AtChat.Go, Evergreen.V59.AtChat.GuildName, Evergreen.V65.AtChat.Id, Evergreen.V59.AtChat.IdArray, Evergreen.V65.AtChat.LinkedAndOtherDiscordUsers, Evergreen.V59.AtChat.Local, Evergreen.V65.AtChat.Log, Evergreen.V59.AtChat.MembersAndOwner, Evergreen.V65.AtChat.Message, Evergreen.V65.AtChat.MessageArray, Evergreen.V65.AtChat.MuteSettings, Evergreen.V65.AtChat.Pagination, Evergreen.V65.AtChat.PeerToPeer, Evergreen.V59.AtChat.PersonName, Evergreen.V59.AtChat.Ports, Evergreen.V59.AtChat.Postmark, Evergreen.V59.AtChat.Range, Evergreen.V65.AtChat.RichText, Evergreen.V59.AtChat.SafeFloat, Evergreen.V59.AtChat.SecretId, Evergreen.V59.AtChat.SessionIdHash, Evergreen.V65.AtChat.SheepGame, Evergreen.V59.AtChat.Slack, Evergreen.V64.AtChat.Sticker, Evergreen.V65.AtChat.TextEditor, Evergreen.V65.AtChat.Thread, Evergreen.V59.AtChat.TimeInMinutes, Evergreen.V65.AtChat.ToBackendLog, Evergreen.V74.AtChat.Types, Evergreen.V59.AtChat.UInt64, Evergreen.V59.AtChat.Url, Evergreen.V59.AtChat.UserAgent, Evergreen.V59.AtChat.UserColor, Evergreen.V65.AtChat.UserSession, Evergreen.V65.AtChat.VisibleMessages, Evergreen.V59.AtChat.X25519, Evergreen.V63.Atlas, Evergreen.V70.Audio, Evergreen.V63.Audio.SourceId, Evergreen.V70.AudioFile, Evergreen.V70.AuditLog, Evergreen.V71.Blogs, Evergreen.V63.Blogs.PostId, Evergreen.V69.Blogs.Types, Evergreen.V71.Bluesky, Evergreen.V63.Bluesky.Api, Evergreen.V63.Bluesky.Did, Evergreen.V63.Bluesky.PostUri, Evergreen.V69.Bluesky.Types, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V69.Calculator, Evergreen.V69.Calculator.Types, Evergreen.V63.Calendar, Evergreen.V61.Calendar.ICal, Evergreen.V63.Calendar.LinkId, Evergreen.V69.Calendar.Types, Evergreen.V61.Calendar.Zone, Evergreen.V64.Chess, Evergreen.V63.Chess.Api, Evergreen.V64.Chess.Board, Evergreen.V59.Chess.Bot, Evergreen.V63.Chess.Computer, Evergreen.V63.Chess.GameId, Evergreen.V63.Chess.History, Evergreen.V59.Chess.Rules, Evergreen.V59.Chess.Sounds, Evergreen.V59.Chess.Stream, Evergreen.V69.Chess.Types, Evergreen.V63.Chess.UserId, Evergreen.V73.Code, Evergreen.V34.Code.Annotate, Evergreen.V60.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V60.Code.Module, Evergreen.V63.Code.StashId, Evergreen.V73.Code.Suggest, Evergreen.V73.Code.Types, Evergreen.V60.Code.Undo, Evergreen.V66.CodeEditor, Evergreen.V60.CodeEditor.Declarations, Evergreen.V66.CodeEditor.Document, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V60.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V60.Compiler.Parse.Declaration, Evergreen.V60.Compiler.Parse.Module, Evergreen.V64.Coord, Evergreen.V29.Data.Map, Evergreen.V74.Display, Evergreen.V71.Doom, Evergreen.V71.Doom.Machine, Evergreen.V70.Doom.Screen, Evergreen.V70.Doom.Sounds, Evergreen.V71.Doom.Types, Evergreen.V70.Doom.Wads, Evergreen.V53.Drawing, Evergreen.V69.Editor, Evergreen.V69.Editor.Types, Evergreen.V63.Effect, Evergreen.V70.ElmDoom.Angle, Evergreen.V70.ElmDoom.Audio.Music, Evergreen.V70.ElmDoom.Audio.Sound, Evergreen.V71.ElmDoom.Automap, Evergreen.V70.ElmDoom.Config, Evergreen.V70.ElmDoom.Data, Evergreen.V70.ElmDoom.Defs, Evergreen.V70.ElmDoom.Demo, Evergreen.V71.ElmDoom.Engine, Evergreen.V70.ElmDoom.Event, Evergreen.V70.ElmDoom.Finale, Evergreen.V70.ElmDoom.Fixed, Evergreen.V70.ElmDoom.Game, Evergreen.V70.ElmDoom.Gfx, Evergreen.V70.ElmDoom.Hud.Messages, Evergreen.V70.ElmDoom.Hud.StatusBar, Evergreen.V70.ElmDoom.Info.MobjType, Evergreen.V70.ElmDoom.Info.Sfx, Evergreen.V70.ElmDoom.Info.Sprite, Evergreen.V70.ElmDoom.Info.State, Evergreen.V70.ElmDoom.Input, Evergreen.V70.ElmDoom.Intermission, Evergreen.V70.ElmDoom.Level, Evergreen.V70.ElmDoom.Menu, Evergreen.V70.ElmDoom.Mobj, Evergreen.V70.ElmDoom.Play.Env, Evergreen.V70.ElmDoom.Play.Setup, Evergreen.V70.ElmDoom.Player, Evergreen.V70.ElmDoom.Random, Evergreen.V71.ElmDoom.Render.Data, Evergreen.V71.ElmDoom.Render.Internal, Evergreen.V70.ElmDoom.Render.Mem, Evergreen.V71.ElmDoom.Shell, Evergreen.V70.ElmDoom.Sound, Evergreen.V70.ElmDoom.Thinker, Evergreen.V70.ElmDoom.Ticcmd, Evergreen.V70.ElmDoom.Video, Evergreen.V70.ElmDoom.Video.Internal, Evergreen.V70.ElmDoom.Wad, Evergreen.V70.ElmDoom.Wipe, Evergreen.V70.ElmDoom.World, Evergreen.V66.ElmSyntax, Evergreen.V69.Elmboy, Evergreen.V69.Email, Evergreen.V63.Email.Imap, Evergreen.V69.Email.Types, Evergreen.V63.Email.Uid, Evergreen.V56.Emoji, Evergreen.V64.FilePicker.Types, Evergreen.V71.GameBoy, Evergreen.V57.GameBoy.Catalogue, Evergreen.V69.GameBoy.Types, Evergreen.V59.Generated.PackageSources, Evergreen.V63.Git.CommitHash, Evergreen.V69.Git.Types, Evergreen.V73.GithubApiKey, Evergreen.V70.GoGame, Evergreen.V68.GoGame.Bot, Evergreen.V68.GoGame.Rules, Evergreen.V69.GoGame.Types, Evergreen.V69.HackerNews, Evergreen.V69.HackerNews.Types, Evergreen.V46.HostMessage, Evergreen.V64.Image, Evergreen.V65.ImageCache, Evergreen.V68.Inspect, Evergreen.V69.Install, Evergreen.V69.Install.Types, Evergreen.V68.Interpreter.Machine, Evergreen.V68.Interpreter.Program, Evergreen.V74.Interpreter.Shims, Evergreen.V60.Interpreter.Syntax, Evergreen.V68.Interpreter.Types, Evergreen.V57.Layout, Evergreen.V64.LiveVideo, Evergreen.V71.MediaViewer, Evergreen.V69.MediaViewer.Types, Evergreen.V70.MediaViewer.Videos, Evergreen.V65.Microphone, Evergreen.V72.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V72.MidiViewer.Types, Evergreen.V57.ModelViewer, Evergreen.V69.ModelViewer.Types, Evergreen.V56.Mp3, Evergreen.V61.Mp4, Evergreen.V68.MsgHistory, Evergreen.V70.Music, Evergreen.V56.Music.Archive, Evergreen.V63.Music.SongId, Evergreen.V69.Music.Types, Evergreen.V69.Network, Evergreen.V29.Network.Ipv4, Evergreen.V69.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V69.News.Types, Evergreen.V59.Nonempty, Evergreen.V52.NonemptyArray, Evergreen.V59.NonemptyDict, Evergreen.V59.NonemptySet, Evergreen.V59.NonemptyString, Evergreen.V58.Notifications, Evergreen.V62.Opus, Evergreen.V64.Opus.Encoder, Evergreen.V74.Paint.ColorSpace, Evergreen.V74.Paint.Types, Evergreen.V56.PictureInfo, Evergreen.V71.Reddit, Evergreen.V69.Reddit.Api, Evergreen.V63.Reddit.CommentId, Evergreen.V69.Reddit.Messages, Evergreen.V63.Reddit.PostId, Evergreen.V70.Reddit.Types, Evergreen.V74.Replay, Evergreen.V74.Replay.Stepper, Evergreen.V70.Replay.Types, Evergreen.V66.Rules.AllConstructors, Evergreen.V60.Rules.Ast, Evergreen.V66.Rules.Config, Evergreen.V62.Rules.Halts, Evergreen.V62.Rules.Halts.SizeChange, Evergreen.V66.Rules.Local, Evergreen.V66.Rules.ModuleHeaders, Evergreen.V60.Rules.OnlyOwnUiIds, Evergreen.V66.Rules.Project, Evergreen.V60.Rules.QualifiedImports, Evergreen.V66.Rules.Run, Evergreen.V66.Rules.UnusedCode, Evergreen.V66.Rules.UnusedExports, Evergreen.V71.SavedPictures, Evergreen.V57.SoundVolume, Evergreen.V58.SourceCode, Evergreen.V56.Spreadsheet, Evergreen.V69.Spreadsheet.Types, Evergreen.V66.Sprite, Evergreen.V58.Sprites, Evergreen.V56.StartupSound, Evergreen.V70.Streamed, Evergreen.V68.Syncthing, Evergreen.V63.Syncthing.DeviceId, Evergreen.V63.Syncthing.FolderId, Evergreen.V56.Syncthing.Protobuf, Evergreen.V67.Syncthing.Protocol, Evergreen.V72.Syncthing.Types, Evergreen.V74.SystemInfo, Evergreen.V74.SystemInfo.Types, Evergreen.V70.TextCursor, Evergreen.V66.TextInput, Evergreen.V67.TextInputMultiline, Evergreen.V57.TicTacToe, Evergreen.V69.TicTacToe.Types, Evergreen.V66.TypeCheck, Evergreen.V60.TypeCheck.Changes, Evergreen.V66.TypeCheck.Run, Evergreen.V66.TypeCheck.Saved, Evergreen.V71.Ui, Evergreen.V54.Units, Evergreen.V49.VectorEditor.Fill, Evergreen.V70.VideoFile, Evergreen.V64.VideoFile.FileId, Evergreen.V64.VideoStream, Evergreen.V61.Vorbis, Evergreen.V63.Weather, Evergreen.V69.Weather.Types, Evergreen.V71.WebViewer, Evergreen.V71.WebViewer.Picture, Evergreen.V69.WebViewer.Types, Evergreen.V71.Wikipedia, Evergreen.V56.Wikipedia.Api, Evergreen.V69.Wikipedia.Types, Evergreen.V72.Workers, Evergreen.V71.WorldMap, Evergreen.V59.WorldMap.Api, Evergreen.V69.WorldMap.Types, Evergreen.V61.Xm, Evergreen.V73.YouTube, Evergreen.V73.YouTube.Api, Evergreen.V63.YouTube.Bilibili, Evergreen.V73.YouTube.Player, Evergreen.V62.YouTube.Subtitles, Evergreen.V73.YouTube.Types, Evergreen.V73.YouTube.Vimeo.
A function of version 75 can still be called as `Evergreen.V75.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Dict
import Evergreen.V59.AtChat.Encryption
import Evergreen.V59.AtChat.IdArray
import Evergreen.V59.AtChat.Local
import Evergreen.V59.AtChat.MembersAndOwner
import Evergreen.V59.Nonempty
import Evergreen.V59.NonemptyDict
import Evergreen.V59.OneOrGreater
import Evergreen.V65.AtChat.DmChannel
import Evergreen.V65.AtChat.Game
import Evergreen.V65.AtChat.Pagination
import Evergreen.V65.AtChat.SetViewing
import Evergreen.V65.AtChat.User
import Evergreen.V65.AtChat.UserSession
import Evergreen.V65.AtChat.WordSpellingGame
import Evergreen.V70.TextCursor
import Evergreen.V71.ActiveTime
import Evergreen.V71.Ui
import Evergreen.V74.AtChat
import Evergreen.V74.AtChat.LocalState
import Evergreen.V74.AtChat.Pages.Admin
import Evergreen.V74.AtChat.Protocol
import Evergreen.V74.FilePicker
import Evergreen.V74.Main
import Evergreen.V74.Paint
import Evergreen.V74.PictureZoom
import Evergreen.V74.UiId
import Evergreen.V74.VectorEditor
import Evergreen.V74.VectorEditor.Shape
import Evergreen.V74.VectorEditor.Types
import Evergreen.V75.AtChat
import Evergreen.V75.AtChat.DmChannel
import Evergreen.V75.AtChat.Game
import Evergreen.V75.AtChat.LocalState
import Evergreen.V75.AtChat.Pages.Admin
import Evergreen.V75.AtChat.Protocol
import Evergreen.V75.AtChat.SetViewing
import Evergreen.V75.AtChat.User
import Evergreen.V75.AtChat.WordSpellingGame
import Evergreen.V75.FilePicker
import Evergreen.V75.Main
import Evergreen.V75.OneOrGreater
import Evergreen.V75.Paint
import Evergreen.V75.PictureZoom
import Evergreen.V75.UiId
import Evergreen.V75.VectorEditor
import Evergreen.V75.VectorEditor.Shape
import Evergreen.V75.VectorEditor.Types
import Quantity
import SeqDict


model : Evergreen.V74.Main.Model -> Evergreen.V75.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V74.Main.Model -> Evergreen.V75.Main.Model
migrate_Main_Model old =
    { displays = old.displays
    , displaySettings = old.displaySettings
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
    , paint = migrate_Paint_Model old.paint
    , vectorEditor = migrate_VectorEditor_Model old.vectorEditor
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


migrate_AtChat_Model : Evergreen.V74.AtChat.Model -> Evergreen.V75.AtChat.Model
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
    , toggledServers = old.toggledServers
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


migrate_FilePicker_Model : Evergreen.V74.FilePicker.Model -> Evergreen.V75.FilePicker.Model
migrate_FilePicker_Model old =
    Maybe.map (\w3_r2 -> { for = migrate_UiId_App w3_r2.for, tab = w3_r2.tab }) old


migrate_Main_PowerAction : Evergreen.V74.Main.PowerAction -> Evergreen.V75.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V74.Main.PowerOff ->
            Evergreen.V75.Main.PowerOff

        Evergreen.V74.Main.Restart ->
            Evergreen.V75.Main.Restart


migrate_Main_ScreenCapture : Evergreen.V74.Main.ScreenCapture -> Evergreen.V75.Main.ScreenCapture
migrate_Main_ScreenCapture old =
    case old of
        Evergreen.V74.Main.PrintScreenHeld w3_x0 ->
            Evergreen.V75.Main.PrintScreenHeld w3_x0

        Evergreen.V74.Main.Recording w3_x0 ->
            Evergreen.V75.Main.Recording w3_x0


migrate_Paint_Model : Evergreen.V74.Paint.Model -> Evergreen.V75.Paint.Model
migrate_Paint_Model old =
    { canvas = migrate_Paint_Canvas old.canvas
    , color = old.color
    , space = old.space
    , channels = old.channels
    , pickingColor = old.pickingColor
    , brush = old.brush
    , tool = old.tool
    , dithering = old.dithering
    , ditherLevel = migrate_OneOrGreater_OneOrGreater old.ditherLevel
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


migrate_PictureZoom_Model : Evergreen.V74.PictureZoom.Model -> Evergreen.V75.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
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


migrate_UiId_App : Evergreen.V74.UiId.App -> Evergreen.V75.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V74.UiId.AboutApp ->
            Evergreen.V75.UiId.AboutApp

        Evergreen.V74.UiId.NewsApp ->
            Evergreen.V75.UiId.NewsApp

        Evergreen.V74.UiId.HackerNewsApp ->
            Evergreen.V75.UiId.HackerNewsApp

        Evergreen.V74.UiId.EmailApp ->
            Evergreen.V75.UiId.EmailApp

        Evergreen.V74.UiId.WebViewerApp ->
            Evergreen.V75.UiId.WebViewerApp

        Evergreen.V74.UiId.AsciiCollabApp ->
            Evergreen.V75.UiId.AsciiCollabApp

        Evergreen.V74.UiId.CalculatorApp ->
            Evergreen.V75.UiId.CalculatorApp

        Evergreen.V74.UiId.TicTacToeApp ->
            Evergreen.V75.UiId.TicTacToeApp

        Evergreen.V74.UiId.PaintApp ->
            Evergreen.V75.UiId.PaintApp

        Evergreen.V74.UiId.VectorEditorApp ->
            Evergreen.V75.UiId.VectorEditorApp

        Evergreen.V74.UiId.EditorApp ->
            Evergreen.V75.UiId.EditorApp

        Evergreen.V74.UiId.CodeApp ->
            Evergreen.V75.UiId.CodeApp

        Evergreen.V74.UiId.MediaViewerApp ->
            Evergreen.V75.UiId.MediaViewerApp

        Evergreen.V74.UiId.InstallApp ->
            Evergreen.V75.UiId.InstallApp

        Evergreen.V74.UiId.GitApp ->
            Evergreen.V75.UiId.GitApp

        Evergreen.V74.UiId.ModelViewerApp ->
            Evergreen.V75.UiId.ModelViewerApp

        Evergreen.V74.UiId.MidiViewerApp ->
            Evergreen.V75.UiId.MidiViewerApp

        Evergreen.V74.UiId.SystemInfoApp ->
            Evergreen.V75.UiId.SystemInfoApp

        Evergreen.V74.UiId.NetworkApp ->
            Evergreen.V75.UiId.NetworkApp

        Evergreen.V74.UiId.WeatherApp ->
            Evergreen.V75.UiId.WeatherApp

        Evergreen.V74.UiId.ChessApp ->
            Evergreen.V75.UiId.ChessApp

        Evergreen.V74.UiId.BlueskyApp ->
            Evergreen.V75.UiId.BlueskyApp

        Evergreen.V74.UiId.BlogsApp ->
            Evergreen.V75.UiId.BlogsApp

        Evergreen.V74.UiId.RedditApp ->
            Evergreen.V75.UiId.RedditApp

        Evergreen.V74.UiId.GameBoyApp ->
            Evergreen.V75.UiId.GameBoyApp

        Evergreen.V74.UiId.WorldMapApp ->
            Evergreen.V75.UiId.WorldMapApp

        Evergreen.V74.UiId.WikipediaApp ->
            Evergreen.V75.UiId.WikipediaApp

        Evergreen.V74.UiId.MusicApp ->
            Evergreen.V75.UiId.MusicApp

        Evergreen.V74.UiId.SpreadsheetApp ->
            Evergreen.V75.UiId.SpreadsheetApp

        Evergreen.V74.UiId.SyncthingApp ->
            Evergreen.V75.UiId.SyncthingApp

        Evergreen.V74.UiId.AtChatApp ->
            Evergreen.V75.UiId.AtChatApp

        Evergreen.V74.UiId.CalendarApp ->
            Evergreen.V75.UiId.CalendarApp

        Evergreen.V74.UiId.YouTubeApp ->
            Evergreen.V75.UiId.YouTubeApp

        Evergreen.V74.UiId.GoGameApp ->
            Evergreen.V75.UiId.GoGameApp

        Evergreen.V74.UiId.DoomApp ->
            Evergreen.V75.UiId.DoomApp


migrate_UiId_UiId : Evergreen.V74.UiId.UiId -> Evergreen.V75.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V74.UiId.SystemInfo w3_x0 ->
            Evergreen.V75.UiId.SystemInfo w3_x0

        Evergreen.V74.UiId.Editor w3_x0 ->
            Evergreen.V75.UiId.Editor w3_x0

        Evergreen.V74.UiId.Weather w3_x0 ->
            Evergreen.V75.UiId.Weather w3_x0

        Evergreen.V74.UiId.PowerOffButton ->
            Evergreen.V75.UiId.PowerOffButton

        Evergreen.V74.UiId.RestartButton ->
            Evergreen.V75.UiId.RestartButton

        Evergreen.V74.UiId.ConfirmPowerButton ->
            Evergreen.V75.UiId.ConfirmPowerButton

        Evergreen.V74.UiId.CancelPowerButton ->
            Evergreen.V75.UiId.CancelPowerButton

        Evergreen.V74.UiId.RetryJobButton w3_x0 ->
            Evergreen.V75.UiId.RetryJobButton w3_x0

        Evergreen.V74.UiId.StopJobButton w3_x0 ->
            Evergreen.V75.UiId.StopJobButton w3_x0

        Evergreen.V74.UiId.NotificationButton w3_x0 ->
            Evergreen.V75.UiId.NotificationButton w3_x0

        Evergreen.V74.UiId.BrightnessDownButton ->
            Evergreen.V75.UiId.BrightnessDownButton

        Evergreen.V74.UiId.BrightnessUpButton ->
            Evergreen.V75.UiId.BrightnessUpButton

        Evergreen.V74.UiId.VolumeDownButton ->
            Evergreen.V75.UiId.VolumeDownButton

        Evergreen.V74.UiId.VolumeUpButton ->
            Evergreen.V75.UiId.VolumeUpButton

        Evergreen.V74.UiId.MuteButton ->
            Evergreen.V75.UiId.MuteButton

        Evergreen.V74.UiId.TestSoundButton ->
            Evergreen.V75.UiId.TestSoundButton

        Evergreen.V74.UiId.OlderSoundDriverButton ->
            Evergreen.V75.UiId.OlderSoundDriverButton

        Evergreen.V74.UiId.Network w3_x0 ->
            Evergreen.V75.UiId.Network w3_x0

        Evergreen.V74.UiId.Calculator w3_x0 ->
            Evergreen.V75.UiId.Calculator w3_x0

        Evergreen.V74.UiId.TicTacToe w3_x0 ->
            Evergreen.V75.UiId.TicTacToe w3_x0

        Evergreen.V74.UiId.Paint w3_x0 ->
            Evergreen.V75.UiId.Paint w3_x0

        Evergreen.V74.UiId.Code w3_x0 ->
            Evergreen.V75.UiId.Code w3_x0

        Evergreen.V74.UiId.News w3_x0 ->
            Evergreen.V75.UiId.News w3_x0

        Evergreen.V74.UiId.HackerNews w3_x0 ->
            Evergreen.V75.UiId.HackerNews w3_x0

        Evergreen.V74.UiId.AsciiCollab w3_x0 ->
            Evergreen.V75.UiId.AsciiCollab w3_x0

        Evergreen.V74.UiId.Email w3_x0 ->
            Evergreen.V75.UiId.Email w3_x0

        Evergreen.V74.UiId.WebViewer w3_x0 ->
            Evergreen.V75.UiId.WebViewer w3_x0

        Evergreen.V74.UiId.MediaViewer w3_x0 ->
            Evergreen.V75.UiId.MediaViewer w3_x0

        Evergreen.V74.UiId.Install w3_x0 ->
            Evergreen.V75.UiId.Install w3_x0

        Evergreen.V74.UiId.Git w3_x0 ->
            Evergreen.V75.UiId.Git w3_x0

        Evergreen.V74.UiId.ModelViewer w3_x0 ->
            Evergreen.V75.UiId.ModelViewer w3_x0

        Evergreen.V74.UiId.MidiViewer w3_x0 ->
            Evergreen.V75.UiId.MidiViewer w3_x0

        Evergreen.V74.UiId.VectorEditor w3_x0 ->
            Evergreen.V75.UiId.VectorEditor (migrate_VectorEditor_Types_UiId w3_x0)

        Evergreen.V74.UiId.Chess w3_x0 ->
            Evergreen.V75.UiId.Chess w3_x0

        Evergreen.V74.UiId.Bluesky w3_x0 ->
            Evergreen.V75.UiId.Bluesky w3_x0

        Evergreen.V74.UiId.Blogs w3_x0 ->
            Evergreen.V75.UiId.Blogs w3_x0

        Evergreen.V74.UiId.Reddit w3_x0 ->
            Evergreen.V75.UiId.Reddit w3_x0

        Evergreen.V74.UiId.GameBoy w3_x0 ->
            Evergreen.V75.UiId.GameBoy w3_x0

        Evergreen.V74.UiId.WorldMap w3_x0 ->
            Evergreen.V75.UiId.WorldMap w3_x0

        Evergreen.V74.UiId.Wikipedia w3_x0 ->
            Evergreen.V75.UiId.Wikipedia w3_x0

        Evergreen.V74.UiId.Music w3_x0 ->
            Evergreen.V75.UiId.Music w3_x0

        Evergreen.V74.UiId.Spreadsheet w3_x0 ->
            Evergreen.V75.UiId.Spreadsheet w3_x0

        Evergreen.V74.UiId.Syncthing w3_x0 ->
            Evergreen.V75.UiId.Syncthing w3_x0

        Evergreen.V74.UiId.AtChat w3_x0 ->
            Evergreen.V75.UiId.AtChat w3_x0

        Evergreen.V74.UiId.Replay w3_x0 ->
            Evergreen.V75.UiId.Replay w3_x0

        Evergreen.V74.UiId.Calendar w3_x0 ->
            Evergreen.V75.UiId.Calendar w3_x0

        Evergreen.V74.UiId.SaveablePicture w3_x0 ->
            Evergreen.V75.UiId.SaveablePicture w3_x0

        Evergreen.V74.UiId.SavePictureButton w3_x0 ->
            Evergreen.V75.UiId.SavePictureButton w3_x0

        Evergreen.V74.UiId.PictureZoomOverlay ->
            Evergreen.V75.UiId.PictureZoomOverlay

        Evergreen.V74.UiId.FilePicker w3_x0 ->
            Evergreen.V75.UiId.FilePicker w3_x0

        Evergreen.V74.UiId.YouTube w3_x0 ->
            Evergreen.V75.UiId.YouTube w3_x0

        Evergreen.V74.UiId.GoGame w3_x0 ->
            Evergreen.V75.UiId.GoGame w3_x0

        Evergreen.V74.UiId.Doom w3_x0 ->
            Evergreen.V75.UiId.Doom w3_x0

        Evergreen.V74.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V75.UiId.UiSourceMapLine w3_x0

        Evergreen.V74.UiId.Lazy w3_x0 ->
            Evergreen.V75.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V74.UiId.AppFrame w3_x0 ->
            Evergreen.V75.UiId.AppFrame (migrate_UiId_App w3_x0)

        Evergreen.V74.UiId.AppListOverlay ->
            Evergreen.V75.UiId.AppListOverlay

        Evergreen.V74.UiId.AppListStart w3_x0 ->
            Evergreen.V75.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V74.UiId.AppListPanel ->
            Evergreen.V75.UiId.AppListPanel

        Evergreen.V74.UiId.WindowCloseButton w3_x0 ->
            Evergreen.V75.UiId.WindowCloseButton (migrate_UiId_App w3_x0)

        Evergreen.V74.UiId.WindowCloseOthersButton w3_x0 ->
            Evergreen.V75.UiId.WindowCloseOthersButton (migrate_UiId_App w3_x0)

        Evergreen.V74.UiId.WindowMuteButton w3_x0 ->
            Evergreen.V75.UiId.WindowMuteButton (migrate_UiId_App w3_x0)

        Evergreen.V74.UiId.WindowVolumeSlider w3_x0 ->
            Evergreen.V75.UiId.WindowVolumeSlider (migrate_UiId_App w3_x0)

        Evergreen.V74.UiId.AppListText ->
            Evergreen.V75.UiId.AppListText


migrate_VectorEditor_Model : Evergreen.V74.VectorEditor.Model -> Evergreen.V75.VectorEditor.Model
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
    , panel = Evergreen.V75.VectorEditor.Types.PreviewPanel
    , saved = old.saved
    , deleting = old.deleting
    , picking = old.picking
    , space = old.space
    , channels = old.channels
    , pickingColor = old.pickingColor
    , sliding = old.sliding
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


migrate_AtChat_CallVideoId : Evergreen.V74.AtChat.CallVideoId -> Evergreen.V75.AtChat.CallVideoId
migrate_AtChat_CallVideoId old =
    { sender = old.sender
    , source = migrate_AtChat_CallVideoSource old.source
    }


migrate_AtChat_Connection : Evergreen.V74.AtChat.Connection -> Evergreen.V75.AtChat.Connection
migrate_AtChat_Connection old =
    case old of
        Evergreen.V74.AtChat.Disconnected w3_x0 ->
            Evergreen.V75.AtChat.Disconnected w3_x0

        Evergreen.V74.AtChat.WaitingForId ->
            Evergreen.V75.AtChat.WaitingForId

        Evergreen.V74.AtChat.Connecting ->
            Evergreen.V75.AtChat.Connecting

        Evergreen.V74.AtChat.Connected ->
            Evergreen.V75.AtChat.Connected

        Evergreen.V74.AtChat.Outdated w3_x0 ->
            Evergreen.V75.AtChat.Outdated w3_x0


migrate_AtChat_Decrypted : Evergreen.V74.AtChat.Decrypted -> Evergreen.V75.AtChat.Decrypted
migrate_AtChat_Decrypted old =
    SeqDict.fromList
        (List.map
            (\( w3_p1_k, w3_p1_v ) ->
                ( migrate_AtChat_Encryption_EncryptedData w3_p1_k, Maybe.map migrate_AtChat_Content w3_p1_v )
            )
            (SeqDict.toList old)
        )


migrate_AtChat_MicrophoneState : Evergreen.V74.AtChat.MicrophoneState -> Evergreen.V75.AtChat.MicrophoneState
migrate_AtChat_MicrophoneState old =
    case old of
        Evergreen.V74.AtChat.MicrophoneOff w3_x0 ->
            Evergreen.V75.AtChat.MicrophoneOff w3_x0

        Evergreen.V74.AtChat.MicrophoneOn w3_x0 ->
            Evergreen.V75.AtChat.MicrophoneOn w3_x0


migrate_AtChat_PictureState : Evergreen.V74.AtChat.PictureState -> Evergreen.V75.AtChat.PictureState
migrate_AtChat_PictureState old =
    case old of
        Evergreen.V74.AtChat.PictureLoading ->
            Evergreen.V75.AtChat.PictureLoading

        Evergreen.V74.AtChat.PictureLoaded w3_x0 ->
            Evergreen.V75.AtChat.PictureLoaded w3_x0

        Evergreen.V74.AtChat.PictureFailed ->
            Evergreen.V75.AtChat.PictureFailed


migrate_AtChat_State : Evergreen.V74.AtChat.State -> Evergreen.V75.AtChat.State
migrate_AtChat_State old =
    case old of
        Evergreen.V74.AtChat.CheckingLogin ->
            Evergreen.V75.AtChat.CheckingLogin

        Evergreen.V74.AtChat.LoginForm w3_x0 ->
            Evergreen.V75.AtChat.LoginForm (migrate_AtChat_LoginStep w3_x0)

        Evergreen.V74.AtChat.LoggedIn w3_x0 ->
            Evergreen.V75.AtChat.LoggedIn (migrate_AtChat_LoggedInData w3_x0)


migrate_OneOrGreater_OneOrGreater : Evergreen.V59.OneOrGreater.OneOrGreater -> Evergreen.V75.OneOrGreater.OneOrGreater
migrate_OneOrGreater_OneOrGreater old =
    case old of
        Evergreen.V59.OneOrGreater.OneOrGreater w3_x0 ->
            Evergreen.V75.OneOrGreater.OneOrGreater w3_x0


migrate_Paint_Canvas : Evergreen.V74.Paint.Canvas -> Evergreen.V75.Paint.Canvas
migrate_Paint_Canvas old =
    { width = old.width
    , height = old.height
    , chunks = old.chunks
    }


migrate_Paint_Saved : Evergreen.V74.Paint.Saved -> Evergreen.V75.Paint.Saved
migrate_Paint_Saved old =
    old


migrate_Paint_Stroke : Evergreen.V74.Paint.Stroke -> Evergreen.V75.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }


migrate_PictureZoom_Zoom : Evergreen.V74.PictureZoom.Zoom -> Evergreen.V75.PictureZoom.Zoom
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


migrate_Ui_UiState : (old_id -> new_id) -> Evergreen.V71.Ui.UiState old_id -> Evergreen.V71.Ui.UiState new_id
migrate_Ui_UiState migrate_id old =
    case old of
        Evergreen.V71.Ui.UiState w3_x0 ->
            Evergreen.V71.Ui.UiState
                (SeqDict.fromList
                    (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, w3_p1_v )) (SeqDict.toList w3_x0))
                )


migrate_UiId_LazyKey : Evergreen.V74.UiId.LazyKey -> Evergreen.V75.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V74.UiId.Restored ->
            Evergreen.V75.UiId.Restored


migrate_VectorEditor_Types_UiId : Evergreen.V74.VectorEditor.Types.UiId -> Evergreen.V75.VectorEditor.Types.UiId
migrate_VectorEditor_Types_UiId old =
    case old of
        Evergreen.V74.VectorEditor.Types.Canvas ->
            Evergreen.V75.VectorEditor.Types.Canvas

        Evergreen.V74.VectorEditor.Types.UndoButton ->
            Evergreen.V75.VectorEditor.Types.UndoButton

        Evergreen.V74.VectorEditor.Types.RedoButton ->
            Evergreen.V75.VectorEditor.Types.RedoButton

        Evergreen.V74.VectorEditor.Types.AddLayerButton ->
            Evergreen.V75.VectorEditor.Types.AddLayerButton

        Evergreen.V74.VectorEditor.Types.DuplicateButton ->
            Evergreen.V75.VectorEditor.Types.DuplicateButton

        Evergreen.V74.VectorEditor.Types.MirrorButton ->
            Evergreen.V75.VectorEditor.Types.MirrorButton

        Evergreen.V74.VectorEditor.Types.LayersViewport ->
            Evergreen.V75.VectorEditor.Types.LayersViewport

        Evergreen.V74.VectorEditor.Types.IconSizeButton w3_x0 ->
            Evergreen.V75.VectorEditor.Types.IconSizeButton w3_x0

        Evergreen.V74.VectorEditor.Types.LayerButton w3_x0 ->
            Evergreen.V75.VectorEditor.Types.LayerButton w3_x0

        Evergreen.V74.VectorEditor.Types.MoveLayerUpButton w3_x0 ->
            Evergreen.V75.VectorEditor.Types.MoveLayerUpButton w3_x0

        Evergreen.V74.VectorEditor.Types.MoveLayerDownButton w3_x0 ->
            Evergreen.V75.VectorEditor.Types.MoveLayerDownButton w3_x0

        Evergreen.V74.VectorEditor.Types.RemoveLayerButton w3_x0 ->
            Evergreen.V75.VectorEditor.Types.RemoveLayerButton w3_x0

        Evergreen.V74.VectorEditor.Types.ColorButton w3_x0 ->
            Evergreen.V75.VectorEditor.Types.ColorButton w3_x0

        Evergreen.V74.VectorEditor.Types.ColorSlider w3_x0 ->
            Evergreen.V75.VectorEditor.Types.ColorSlider w3_x0

        Evergreen.V74.VectorEditor.Types.SpaceButton w3_x0 ->
            Evergreen.V75.VectorEditor.Types.SpaceButton w3_x0

        Evergreen.V74.VectorEditor.Types.PickButton ->
            Evergreen.V75.VectorEditor.Types.PickButton

        Evergreen.V74.VectorEditor.Types.SaveButton ->
            Evergreen.V75.VectorEditor.Types.SaveButton

        Evergreen.V74.VectorEditor.Types.NameInput ->
            Evergreen.V75.VectorEditor.Types.NameInput

        Evergreen.V74.VectorEditor.Types.LoadButton ->
            Evergreen.V75.VectorEditor.Types.LoadButton

        Evergreen.V74.VectorEditor.Types.SavedViewport ->
            Evergreen.V75.VectorEditor.Types.SavedViewport

        Evergreen.V74.VectorEditor.Types.SavedButton w3_x0 ->
            Evergreen.V75.VectorEditor.Types.SavedButton w3_x0

        Evergreen.V74.VectorEditor.Types.DeleteSavedButton w3_x0 ->
            Evergreen.V75.VectorEditor.Types.DeleteSavedButton w3_x0

        Evergreen.V74.VectorEditor.Types.RevertButton w3_x0 ->
            Evergreen.V75.VectorEditor.Types.RevertButton w3_x0

        Evergreen.V74.VectorEditor.Types.UsagesViewport ->
            Evergreen.V75.VectorEditor.Types.Canvas

        Evergreen.V74.VectorEditor.Types.UsageButton w3_x0 ->
            Evergreen.V75.VectorEditor.Types.UsageButton w3_x0

        Evergreen.V74.VectorEditor.Types.AddMirrorButton ->
            Evergreen.V75.VectorEditor.Types.AddMirrorButton

        Evergreen.V74.VectorEditor.Types.AddCopiesButton ->
            Evergreen.V75.VectorEditor.Types.AddCopiesButton

        Evergreen.V74.VectorEditor.Types.ModifiersViewport ->
            Evergreen.V75.VectorEditor.Types.Canvas

        Evergreen.V74.VectorEditor.Types.ModifierCheckbox w3_x0 ->
            Evergreen.V75.VectorEditor.Types.ModifierCheckbox (migrate_VectorEditor_Types_ModifierIndex w3_x0)

        Evergreen.V74.VectorEditor.Types.MoveModifierUpButton w3_x0 ->
            Evergreen.V75.VectorEditor.Types.MoveModifierUpButton (migrate_VectorEditor_Types_ModifierIndex w3_x0)

        Evergreen.V74.VectorEditor.Types.MoveModifierDownButton w3_x0 ->
            Evergreen.V75.VectorEditor.Types.MoveModifierDownButton (migrate_VectorEditor_Types_ModifierIndex w3_x0)

        Evergreen.V74.VectorEditor.Types.RemoveModifierButton w3_x0 ->
            Evergreen.V75.VectorEditor.Types.RemoveModifierButton (migrate_VectorEditor_Types_ModifierIndex w3_x0)

        Evergreen.V74.VectorEditor.Types.MirrorAngleSlider w3_x0 ->
            Evergreen.V75.VectorEditor.Types.MirrorAngleSlider (migrate_VectorEditor_Types_ModifierIndex w3_x0)

        Evergreen.V74.VectorEditor.Types.FewerCopiesButton w3_x0 ->
            Evergreen.V75.VectorEditor.Types.FewerCopiesButton (migrate_VectorEditor_Types_ModifierIndex w3_x0)

        Evergreen.V74.VectorEditor.Types.MoreCopiesButton w3_x0 ->
            Evergreen.V75.VectorEditor.Types.MoreCopiesButton (migrate_VectorEditor_Types_ModifierIndex w3_x0)


migrate_VectorEditor_EditorState : Evergreen.V74.VectorEditor.EditorState -> Evergreen.V75.VectorEditor.EditorState
migrate_VectorEditor_EditorState old =
    { layers = List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_VectorEditor_Layer w3_t2_1 )) old.layers
    , currentLayer = old.currentLayer
    , selectedNodes = List.map migrate_VectorEditor_NodeId old.selectedNodes
    }


migrate_VectorEditor_NodeId : Evergreen.V74.VectorEditor.NodeId -> Evergreen.V75.VectorEditor.NodeId
migrate_VectorEditor_NodeId old =
    migrate_VectorEditor_Shape_NodeId old


migrate_AtChat_CallVideoSource : Evergreen.V74.AtChat.CallVideoSource -> Evergreen.V75.AtChat.CallVideoSource
migrate_AtChat_CallVideoSource old =
    case old of
        Evergreen.V74.AtChat.Camera ->
            Evergreen.V75.AtChat.Camera

        Evergreen.V74.AtChat.Screen ->
            Evergreen.V75.AtChat.Screen


migrate_AtChat_Content : Evergreen.V74.AtChat.Content -> Evergreen.V75.AtChat.Content
migrate_AtChat_Content old =
    old


migrate_AtChat_Encryption_EncryptedData :
    Evergreen.V59.AtChat.Encryption.EncryptedData old_a
    -> Evergreen.V59.AtChat.Encryption.EncryptedData new_a
migrate_AtChat_Encryption_EncryptedData old =
    case old of
        Evergreen.V59.AtChat.Encryption.EncryptedData w3_x0 ->
            Evergreen.V59.AtChat.Encryption.EncryptedData w3_x0


migrate_AtChat_LoggedInData : Evergreen.V74.AtChat.LoggedInData -> Evergreen.V75.AtChat.LoggedInData
migrate_AtChat_LoggedInData old =
    { local = migrate_AtChat_Local_Local migrate_AtChat_Protocol_LocalMsg migrate_AtChat_LocalState_LocalState old.local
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


migrate_AtChat_LoginStep : Evergreen.V74.AtChat.LoginStep -> Evergreen.V75.AtChat.LoginStep
migrate_AtChat_LoginStep old =
    case old of
        Evergreen.V74.AtChat.EnterEmail w3_x0 ->
            Evergreen.V75.AtChat.EnterEmail w3_x0

        Evergreen.V74.AtChat.EnterCode w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.EnterCode w3_x0 w3_x1

        Evergreen.V74.AtChat.EnterTwoFactorCode w3_x0 ->
            Evergreen.V75.AtChat.EnterTwoFactorCode w3_x0

        Evergreen.V74.AtChat.EnterName w3_x0 ->
            Evergreen.V75.AtChat.EnterName w3_x0


migrate_PictureZoom_Leaving : Evergreen.V74.PictureZoom.Leaving -> Evergreen.V75.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V74.PictureZoom.Placement -> Evergreen.V75.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V74.PictureZoom.State -> Evergreen.V75.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V74.PictureZoom.Fetching w3_x0 ->
            Evergreen.V75.PictureZoom.Fetching w3_x0

        Evergreen.V74.PictureZoom.Decoding w3_x0 ->
            Evergreen.V75.PictureZoom.Decoding w3_x0

        Evergreen.V74.PictureZoom.Shown w3_x0 ->
            Evergreen.V75.PictureZoom.Shown w3_x0

        Evergreen.V74.PictureZoom.Failed ->
            Evergreen.V75.PictureZoom.Failed


migrate_VectorEditor_Types_ModifierIndex :
    Evergreen.V74.VectorEditor.Types.ModifierIndex
    -> Evergreen.V75.VectorEditor.Types.ModifierIndex
migrate_VectorEditor_Types_ModifierIndex old =
    case old of
        Evergreen.V74.VectorEditor.Types.ModifierIndex w3_x0 ->
            Evergreen.V75.VectorEditor.Types.ModifierIndex w3_x0


migrate_VectorEditor_Layer : Evergreen.V74.VectorEditor.Layer -> Evergreen.V75.VectorEditor.Layer
migrate_VectorEditor_Layer old =
    migrate_VectorEditor_Shape_Layer old


migrate_VectorEditor_Shape_NodeId : Evergreen.V74.VectorEditor.Shape.NodeId -> Evergreen.V75.VectorEditor.Shape.NodeId
migrate_VectorEditor_Shape_NodeId old =
    { pathIndex = old.pathIndex
    , nodeIndex = old.nodeIndex
    }


migrate_AtChat_CallPeers : Evergreen.V74.AtChat.CallPeers -> Evergreen.V75.AtChat.CallPeers
migrate_AtChat_CallPeers old =
    old


migrate_AtChat_Composer : Evergreen.V74.AtChat.Composer -> Evergreen.V75.AtChat.Composer
migrate_AtChat_Composer old =
    { draft = old.draft
    , replyTo = old.replyTo
    , editing = Maybe.map migrate_AtChat_Edit old.editing
    , attachments = SeqDict.map (\_ -> migrate_AtChat_Attachment) old.attachments
    }


migrate_AtChat_ConversationId : Evergreen.V74.AtChat.ConversationId -> Evergreen.V75.AtChat.ConversationId
migrate_AtChat_ConversationId old =
    old


migrate_AtChat_Mention : Evergreen.V74.AtChat.Mention -> Evergreen.V75.AtChat.Mention
migrate_AtChat_Mention old =
    { box = old.box
    , at = old.at
    , trigger = old.trigger
    , query = old.query
    , chosen = old.chosen
    }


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
    Evergreen.V74.AtChat.LocalState.LocalState
    -> Evergreen.V75.AtChat.LocalState.LocalState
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
    , otherSessions = old.otherSessions
    , publicVapidKey = old.publicVapidKey
    , textEditor = old.textEditor
    }


migrate_AtChat_Protocol_LocalMsg : Evergreen.V74.AtChat.Protocol.LocalMsg -> Evergreen.V75.AtChat.Protocol.LocalMsg
migrate_AtChat_Protocol_LocalMsg old =
    case old of
        Evergreen.V74.AtChat.Protocol.LocalChange w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.LocalChange w3_x0 (migrate_AtChat_Protocol_LocalChange w3_x1)

        Evergreen.V74.AtChat.Protocol.ServerChange w3_x0 ->
            Evergreen.V75.AtChat.Protocol.ServerChange (migrate_AtChat_Protocol_ServerChange w3_x0)


migrate_VectorEditor_Shape_Layer : Evergreen.V74.VectorEditor.Shape.Layer -> Evergreen.V75.VectorEditor.Shape.Layer
migrate_VectorEditor_Shape_Layer old =
    { paths = List.map (List.map migrate_VectorEditor_Shape_Node) old.paths
    , color = old.color
    , modifiers = List.map migrate_VectorEditor_Shape_Modifier old.modifiers
    }


migrate_AtChat_Attachment : Evergreen.V74.AtChat.Attachment -> Evergreen.V75.AtChat.Attachment
migrate_AtChat_Attachment old =
    { name = old.name
    , mimeType = old.mimeType
    , size = old.size
    , imageSize = old.imageSize
    , key = old.key
    , upload = old.upload
    , state = migrate_AtChat_UploadState old.state
    }


migrate_AtChat_Edit : Evergreen.V74.AtChat.Edit -> Evergreen.V75.AtChat.Edit
migrate_AtChat_Edit old =
    { number = old.number
    , text = old.text
    }


migrate_AtChat_DmChannel_DiscordFrontendDmChannel :
    Evergreen.V65.AtChat.DmChannel.DiscordFrontendDmChannel
    -> Evergreen.V75.AtChat.DmChannel.DiscordFrontendDmChannel
migrate_AtChat_DmChannel_DiscordFrontendDmChannel old =
    { messages = old.messages
    , visibleMessages = old.visibleMessages
    , lastTypedAt = old.lastTypedAt
    , members = old.members
    , dateDividerDrawings = old.dateDividerDrawings
    }


migrate_AtChat_DmChannel_FrontendDmChannel :
    Evergreen.V65.AtChat.DmChannel.FrontendDmChannel
    -> Evergreen.V75.AtChat.DmChannel.FrontendDmChannel
migrate_AtChat_DmChannel_FrontendDmChannel old =
    { messages = old.messages
    , visibleMessages = old.visibleMessages
    , lastTypedAt = old.lastTypedAt
    , threads = old.threads
    , games = SeqDict.map (\_ -> migrate_AtChat_Game_MatchData) old.games
    , dateDividerDrawings = old.dateDividerDrawings
    , e2ee = migrate_AtChat_DmChannel_E2eeStatus old.e2ee
    }


migrate_AtChat_LocalState_AdminStatus :
    Evergreen.V74.AtChat.LocalState.AdminStatus
    -> Evergreen.V75.AtChat.LocalState.AdminStatus
migrate_AtChat_LocalState_AdminStatus old =
    case old of
        Evergreen.V74.AtChat.LocalState.IsAdmin w3_x0 ->
            Evergreen.V75.AtChat.LocalState.IsAdmin (migrate_AtChat_LocalState_AdminData w3_x0)

        Evergreen.V74.AtChat.LocalState.IsAdminButDataNotLoaded ->
            Evergreen.V75.AtChat.LocalState.IsAdminButDataNotLoaded

        Evergreen.V74.AtChat.LocalState.IsNotAdmin ->
            Evergreen.V75.AtChat.LocalState.IsNotAdmin


migrate_AtChat_LocalState_DiscordFrontendGuild :
    Evergreen.V74.AtChat.LocalState.DiscordFrontendGuild
    -> Evergreen.V75.AtChat.LocalState.DiscordFrontendGuild
migrate_AtChat_LocalState_DiscordFrontendGuild old =
    { name = old.name
    , icon = old.icon
    , channels = SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordFrontendChannel) old.channels
    , categories = SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordCategory) old.categories
    , membersAndOwner = old.membersAndOwner
    , stickers = old.stickers
    , customEmojis = old.customEmojis
    , roles = SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordRole) old.roles
    , lastTypedAt = old.lastTypedAt
    }


migrate_AtChat_LocalState_FrontendGuild :
    Evergreen.V74.AtChat.LocalState.FrontendGuild
    -> Evergreen.V75.AtChat.LocalState.FrontendGuild
migrate_AtChat_LocalState_FrontendGuild old =
    { createdAt = old.createdAt
    , createdBy = old.createdBy
    , name = old.name
    , icon = old.icon
    , channels = SeqDict.map (\_ -> migrate_AtChat_LocalState_FrontendChannel) old.channels
    , membersAndOwner =
        migrate_AtChat_MembersAndOwner_MembersAndOwner
            identity
            migrate_AtChat_LocalState_GuildMember
            old.membersAndOwner
    , invites = old.invites
    , lastTypedAt = old.lastTypedAt
    }


migrate_AtChat_LocalState_JoinGuildError :
    Evergreen.V74.AtChat.LocalState.JoinGuildError
    -> Evergreen.V75.AtChat.LocalState.JoinGuildError
migrate_AtChat_LocalState_JoinGuildError old =
    case old of
        Evergreen.V74.AtChat.LocalState.AlreadyJoined ->
            Evergreen.V75.AtChat.LocalState.AlreadyJoined

        Evergreen.V74.AtChat.LocalState.InviteIsInvalid ->
            Evergreen.V75.AtChat.LocalState.InviteIsInvalid

        Evergreen.V74.AtChat.LocalState.YouAreBanned ->
            Evergreen.V75.AtChat.LocalState.YouAreBanned


migrate_AtChat_LocalState_SlackFrontendDmChannel :
    Evergreen.V74.AtChat.LocalState.SlackFrontendDmChannel
    -> Evergreen.V75.AtChat.LocalState.SlackFrontendDmChannel
migrate_AtChat_LocalState_SlackFrontendDmChannel old =
    { teamId = old.teamId
    , members = old.members
    , messages = old.messages
    , visibleMessages = old.visibleMessages
    , threads = old.threads
    }


migrate_AtChat_LocalState_SlackFrontendWorkspace :
    Evergreen.V74.AtChat.LocalState.SlackFrontendWorkspace
    -> Evergreen.V75.AtChat.LocalState.SlackFrontendWorkspace
migrate_AtChat_LocalState_SlackFrontendWorkspace old =
    { name = old.name
    , icon = old.icon
    , channels = SeqDict.map (\_ -> migrate_AtChat_LocalState_SlackFrontendChannel) old.channels
    , customEmojis = old.customEmojis
    }


migrate_AtChat_User_LocalUser : Evergreen.V65.AtChat.User.LocalUser -> Evergreen.V75.AtChat.User.LocalUser
migrate_AtChat_User_LocalUser old =
    { session = old.session
    , currentlyViewing = old.currentlyViewing
    , user = migrate_AtChat_User_FrontendCurrentUser old.user
    , otherUsers = SeqDict.map (\_ -> migrate_AtChat_User_FrontendUser) old.otherUsers
    , discordUsers = old.discordUsers
    , slackUsers = old.slackUsers
    , linkedSlackUsers = old.linkedSlackUsers
    , slackUsersNeedingAuth = old.slackUsersNeedingAuth
    , timezone = old.timezone
    , userAgent = old.userAgent
    , stickers = old.stickers
    , customEmojis = old.customEmojis
    }


migrate_AtChat_Protocol_LocalChange :
    Evergreen.V74.AtChat.Protocol.LocalChange
    -> Evergreen.V75.AtChat.Protocol.LocalChange
migrate_AtChat_Protocol_LocalChange old =
    case old of
        Evergreen.V74.AtChat.Protocol.Local_Invalid ->
            Evergreen.V75.AtChat.Protocol.Local_Invalid

        Evergreen.V74.AtChat.Protocol.Local_Admin w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_Admin (migrate_AtChat_Pages_Admin_AdminChange w3_x0)

        Evergreen.V74.AtChat.Protocol.Local_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V75.AtChat.Protocol.Local_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6

        Evergreen.V74.AtChat.Protocol.Local_Discord_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V75.AtChat.Protocol.Local_Discord_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5

        Evergreen.V74.AtChat.Protocol.Local_Slack_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V75.AtChat.Protocol.Local_Slack_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5

        Evergreen.V74.AtChat.Protocol.Local_Slack_SendEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V75.AtChat.Protocol.Local_Slack_SendEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4

        Evergreen.V74.AtChat.Protocol.Local_Slack_UnlinkUser w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_Slack_UnlinkUser w3_x0

        Evergreen.V74.AtChat.Protocol.Local_Slack_ReloadUser w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_Slack_ReloadUser w3_x0

        Evergreen.V74.AtChat.Protocol.Local_NewChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Local_NewChannel w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Local_EditChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Local_EditChannel w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Local_DeleteChannel w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_DeleteChannel w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Local_EditGuildName w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_EditGuildName w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Local_DeleteGuild w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_DeleteGuild w3_x0

        Evergreen.V74.AtChat.Protocol.Local_LeaveGuild w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_LeaveGuild w3_x0

        Evergreen.V74.AtChat.Protocol.Local_NewInviteLink w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_NewInviteLink w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Local_DeleteInviteLink w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_DeleteInviteLink w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Local_BanMember w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_BanMember w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Local_NewGuild w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_NewGuild w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Local_MemberTyping w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_MemberTyping w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Local_AddReactionEmoji w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_AddReactionEmoji w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Local_RemoveReactionEmoji w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_RemoveReactionEmoji w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Local_SendEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V75.AtChat.Protocol.Local_SendEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5

        Evergreen.V74.AtChat.Protocol.Local_Discord_SendEditGuildMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V75.AtChat.Protocol.Local_Discord_SendEditGuildMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6

        Evergreen.V74.AtChat.Protocol.Local_Discord_SendEditDmMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V75.AtChat.Protocol.Local_Discord_SendEditDmMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4

        Evergreen.V74.AtChat.Protocol.Local_MemberEditTyping w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_MemberEditTyping w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Local_SetLastViewed w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_SetLastViewed w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Local_DeleteMessage w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_DeleteMessage w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Local_CurrentlyViewing w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_CurrentlyViewing w3_x0 (migrate_AtChat_SetViewing_SetViewing w3_x1)

        Evergreen.V74.AtChat.Protocol.Local_SetName w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_SetName w3_x0

        Evergreen.V74.AtChat.Protocol.Local_LoadChannelMessages w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_LoadChannelMessages
                w3_x0
                w3_x1
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_DmChannel_LoadedMessages w3_x2)

        Evergreen.V74.AtChat.Protocol.Local_LoadThreadMessages w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Local_LoadThreadMessages w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Local_Slack_LoadChannelMessages w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_Slack_LoadChannelMessages w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Local_Slack_LoadThreadMessages w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Local_Slack_LoadThreadMessages w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Local_Discord_LoadChannelMessages w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_Discord_LoadChannelMessages w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Local_Discord_LoadThreadMessages w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Local_Discord_LoadThreadMessages w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Local_SetGuildNotificationLevel w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_SetGuildNotificationLevel
                w3_x0
                (migrate_AtChat_User_NotificationLevel w3_x1)

        Evergreen.V74.AtChat.Protocol.Local_SetDiscordGuildNotificationLevel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_SetDiscordGuildNotificationLevel
                w3_x0
                w3_x1
                (migrate_AtChat_User_NotificationLevel w3_x2)

        Evergreen.V74.AtChat.Protocol.Local_SetSlackWorkspaceNotificationLevel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_SetSlackWorkspaceNotificationLevel
                w3_x0
                w3_x1
                (migrate_AtChat_User_NotificationLevel w3_x2)

        Evergreen.V74.AtChat.Protocol.Local_SetNotificationMode w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_SetNotificationMode w3_x0

        Evergreen.V74.AtChat.Protocol.Local_ExpandUserOptionSection w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_ExpandUserOptionSection w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Local_CollapseUserOptionSection w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_CollapseUserOptionSection w3_x0

        Evergreen.V74.AtChat.Protocol.Local_SetSheepGameQuestions w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_SetSheepGameQuestions w3_x0

        Evergreen.V74.AtChat.Protocol.Local_SetEmailNotifications w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_SetEmailNotifications (migrate_AtChat_User_EmailNotifications w3_x0)

        Evergreen.V74.AtChat.Protocol.Local_SetEmbedVisibility w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_SetEmbedVisibility (migrate_AtChat_User_EmbedVisibility w3_x0)

        Evergreen.V74.AtChat.Protocol.Local_SetDeletedMessageVisibility w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_SetDeletedMessageVisibility
                (migrate_AtChat_User_DeletedMessageVisibility w3_x0)

        Evergreen.V74.AtChat.Protocol.Local_ScheduleAccountDeletion w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_ScheduleAccountDeletion w3_x0

        Evergreen.V74.AtChat.Protocol.Local_CancelAccountDeletion ->
            Evergreen.V75.AtChat.Protocol.Local_CancelAccountDeletion

        Evergreen.V74.AtChat.Protocol.Local_RegisterPushSubscription w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_RegisterPushSubscription w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Local_TextEditor w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_TextEditor w3_x0

        Evergreen.V74.AtChat.Protocol.Local_UnlinkDiscordUser w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_UnlinkDiscordUser w3_x0

        Evergreen.V74.AtChat.Protocol.Local_StartReloadingDiscordUser w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_StartReloadingDiscordUser w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Local_LinkDiscordAcknowledgementIsChecked w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_LinkDiscordAcknowledgementIsChecked w3_x0

        Evergreen.V74.AtChat.Protocol.Local_LinkSlackAcknowledgementIsChecked w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_LinkSlackAcknowledgementIsChecked w3_x0

        Evergreen.V74.AtChat.Protocol.Local_SetDomainWhitelist w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_SetDomainWhitelist w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Local_SetEmojiSkinTone w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_SetEmojiSkinTone w3_x0

        Evergreen.V74.AtChat.Protocol.Local_SetUserColor w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_SetUserColor w3_x0

        Evergreen.V74.AtChat.Protocol.Local_AddCustomEmojisAndStickersToUser w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_AddCustomEmojisAndStickersToUser w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Local_VoiceChatChange w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_VoiceChatChange w3_x0

        Evergreen.V74.AtChat.Protocol.Local_Game w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_Game w3_x0 (migrate_AtChat_Game_LocalChange w3_x1)

        Evergreen.V74.AtChat.Protocol.Local_Drawing w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_Drawing w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Local_SetMuteChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_SetMuteChannel w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Local_SetMuteThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Local_SetMuteThread w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Local_SetMuteDiscordChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Local_SetMuteDiscordChannel w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Local_SetMuteDiscordThread w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V75.AtChat.Protocol.Local_SetMuteDiscordThread w3_x0 w3_x1 w3_x2 w3_x3 w3_x4

        Evergreen.V74.AtChat.Protocol.Local_SetMuteGuild w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_SetMuteGuild w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Local_SetMuteDiscordGuild w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_SetMuteDiscordGuild w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Local_SetMuteSlackWorkspace w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_SetMuteSlackWorkspace w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Local_SetMuteSlackChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Local_SetMuteSlackChannel w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Local_SetMuteSlackThread w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V75.AtChat.Protocol.Local_SetMuteSlackThread w3_x0 w3_x1 w3_x2 w3_x3 w3_x4

        Evergreen.V74.AtChat.Protocol.Local_SetMuteDiscordDm w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_SetMuteDiscordDm w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Local_SetMuteSlackDm w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_SetMuteSlackDm w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Local_SetMuteSlackDmThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Local_SetMuteSlackDmThread w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Local_RequestE2ee w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_RequestE2ee w3_x0

        Evergreen.V74.AtChat.Protocol.Local_DeclineE2eeRequestAsInitiator w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_DeclineE2eeRequestAsInitiator w3_x0

        Evergreen.V74.AtChat.Protocol.Local_DeclineE2eeRequest w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_DeclineE2eeRequest w3_x0

        Evergreen.V74.AtChat.Protocol.Local_SetPublicKey w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_SetPublicKey
                w3_x0
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Protocol_ChannelDataToEncrypt))
                    w3_x1
                )

        Evergreen.V74.AtChat.Protocol.Local_EncryptOldMessages w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_EncryptOldMessages w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Local_DisableE2ee w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Local_DisableE2ee
                w3_x0
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_Protocol_ChannelDataToDecrypt w3_x1)

        Evergreen.V74.AtChat.Protocol.Local_DecryptOldMessages w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_DecryptOldMessages w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Local_SetE2eeRisksAccepted w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_SetE2eeRisksAccepted w3_x0

        Evergreen.V74.AtChat.Protocol.Local_SetGuildOrder w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Local_SetGuildOrder w3_x0

        Evergreen.V74.AtChat.Protocol.Local_AcceptE2ee w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Local_AcceptE2ee
                w3_x0
                w3_x1
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Protocol_ChannelDataToEncrypt))
                    w3_x2
                )

        Evergreen.V74.AtChat.Protocol.Local_SendEncryptedMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V75.AtChat.Protocol.Local_SendEncryptedMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5

        Evergreen.V74.AtChat.Protocol.Local_SendEncryptedEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V75.AtChat.Protocol.Local_SendEncryptedEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4


migrate_AtChat_Protocol_ServerChange :
    Evergreen.V74.AtChat.Protocol.ServerChange
    -> Evergreen.V75.AtChat.Protocol.ServerChange
migrate_AtChat_Protocol_ServerChange old =
    case old of
        Evergreen.V74.AtChat.Protocol.Server_SendMessage w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_SendMessage
                ((\w3_r1 ->
                    { senderId = w3_r1.senderId
                    , sender = migrate_AtChat_User_FrontendUser w3_r1.sender
                    , sentAt = w3_r1.sentAt
                    , guildOrDmId = w3_r1.guildOrDmId
                    , content = w3_r1.content
                    , threadRoute = w3_r1.threadRoute
                    , attachedFiles = w3_r1.attachedFiles
                    , stickers = w3_r1.stickers
                    , repliedToData = migrate_AtChat_Protocol_RepliedToData w3_r1.repliedToData
                    }
                 )
                    w3_x0
                )

        Evergreen.V74.AtChat.Protocol.Server_Slack_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V75.AtChat.Protocol.Server_Slack_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5

        Evergreen.V74.AtChat.Protocol.Server_Slack_EditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V75.AtChat.Protocol.Server_Slack_EditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4

        Evergreen.V74.AtChat.Protocol.Server_Slack_DeleteMessage w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_Slack_DeleteMessage w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_Slack_UnlinkUser w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_Slack_UnlinkUser w3_x0

        Evergreen.V74.AtChat.Protocol.Server_Slack_UserLoaded w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_Slack_UserLoaded w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_Slack_WorkspaceRenamed w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_Slack_WorkspaceRenamed w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_Slack_ChannelRenamed w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_Slack_ChannelRenamed w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Server_Slack_NeedsAuthAgain w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_Slack_NeedsAuthAgain w3_x0

        Evergreen.V74.AtChat.Protocol.Server_Slack_GotMessageEmbed w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_Slack_GotMessageEmbed w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Server_Slack_LinkedUserLoaded w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_Slack_LinkedUserLoaded
                w3_x0
                w3_x1
                ((\w3_r1 ->
                    { workspaces = SeqDict.map (\_ -> migrate_AtChat_LocalState_SlackFrontendWorkspace) w3_r1.workspaces
                    , dmChannels = SeqDict.map (\_ -> migrate_AtChat_LocalState_SlackFrontendDmChannel) w3_r1.dmChannels
                    , users = w3_r1.users
                    , customEmojis = w3_r1.customEmojis
                    , markNewDmsAsViewed = w3_r1.markNewDmsAsViewed
                    }
                 )
                    w3_x2
                )

        Evergreen.V74.AtChat.Protocol.Server_Slack_CustomEmojisLoaded w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_Slack_CustomEmojisLoaded w3_x0

        Evergreen.V74.AtChat.Protocol.Server_Slack_CustomEmojiAdded w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_Slack_CustomEmojiAdded w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Server_Slack_AddReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_Slack_AddReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_Slack_RemoveReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_Slack_RemoveReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_Discord_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V75.AtChat.Protocol.Server_Discord_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6

        Evergreen.V74.AtChat.Protocol.Server_NewChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_NewChannel w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_ImportedChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_ImportedChannel
                w3_x0
                w3_x1
                (migrate_AtChat_LocalState_FrontendChannel w3_x2)

        Evergreen.V74.AtChat.Protocol.Server_EditChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_EditChannel w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_DeleteChannel w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_DeleteChannel w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_EditGuildName w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_EditGuildName w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_DeleteGuild w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_DeleteGuild w3_x0

        Evergreen.V74.AtChat.Protocol.Server_NewInviteLink w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_NewInviteLink w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_DeleteInviteLink w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_DeleteInviteLink w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_MemberJoined w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_MemberJoined w3_x0 w3_x1 w3_x2 (migrate_AtChat_User_FrontendUser w3_x3)

        Evergreen.V74.AtChat.Protocol.Server_MemberLeft w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_MemberLeft w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_YouJoinedGuildByInvite w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_YouJoinedGuildByInvite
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

        Evergreen.V74.AtChat.Protocol.Server_MemberTyping w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_MemberTyping w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_DiscordGuildMemberTyping w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordGuildMemberTyping w3_x0 w3_x1 w3_x2 w3_x3 w3_x4

        Evergreen.V74.AtChat.Protocol.Server_DiscordDmMemberTyping w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordDmMemberTyping w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Server_AddReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_AddReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_CallRecordingStarted w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_CallRecordingStarted w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_CallRecordingUploadProgress w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_CallRecordingUploadProgress w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Server_CallRecordingUploadFinished w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_CallRecordingUploadFinished w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Server_CallRecordingZipBuilt w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_CallRecordingZipBuilt w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Server_RemoveReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_RemoveReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_DiscordAddReactionGuildEmoji w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordAddReactionGuildEmoji w3_x0 w3_x1 w3_x2 w3_x3 w3_x4

        Evergreen.V74.AtChat.Protocol.Server_DiscordAddReactionDmEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordAddReactionDmEmoji w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_DiscordRemoveReactionGuildEmoji w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordRemoveReactionGuildEmoji w3_x0 w3_x1 w3_x2 w3_x3 w3_x4

        Evergreen.V74.AtChat.Protocol.Server_DiscordRemoveReactionDmEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordRemoveReactionDmEmoji w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_SendEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V75.AtChat.Protocol.Server_SendEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5

        Evergreen.V74.AtChat.Protocol.Server_DiscordSendEditGuildMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordSendEditGuildMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6

        Evergreen.V74.AtChat.Protocol.Server_DiscordSendEditDmMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordSendEditDmMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4

        Evergreen.V74.AtChat.Protocol.Server_MemberEditTyping w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_MemberEditTyping w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_DeleteMessage w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_DeleteMessage w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_DiscordDeleteGuildMessage w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordDeleteGuildMessage w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Server_DiscordForumPostDeleted w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordForumPostDeleted w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Server_DiscordDeleteDmMessage w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordDeleteDmMessage w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_SetName w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_SetName w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_SetUserColor w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_SetUserColor w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_SetUserIcon w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_SetUserIcon w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_SetGuildIcon w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_SetGuildIcon w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_PushNotificationsReset w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_PushNotificationsReset w3_x0

        Evergreen.V74.AtChat.Protocol.Server_SetGuildNotificationLevel w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_SetGuildNotificationLevel
                w3_x0
                (migrate_AtChat_User_NotificationLevel w3_x1)

        Evergreen.V74.AtChat.Protocol.Server_SetDiscordGuildNotificationLevel w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_SetDiscordGuildNotificationLevel
                w3_x0
                (migrate_AtChat_User_NotificationLevel w3_x1)

        Evergreen.V74.AtChat.Protocol.Server_SetSlackWorkspaceNotificationLevel w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_SetSlackWorkspaceNotificationLevel
                w3_x0
                (migrate_AtChat_User_NotificationLevel w3_x1)

        Evergreen.V74.AtChat.Protocol.Server_PushNotificationFailed w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_PushNotificationFailed w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_NewSession w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_NewSession w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_LoggedOut w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_LoggedOut w3_x0

        Evergreen.V74.AtChat.Protocol.Server_CurrentlyViewing w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_CurrentlyViewing w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Server_ClientDisconnected w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_ClientDisconnected w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Server_TextEditor w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_TextEditor w3_x0

        Evergreen.V74.AtChat.Protocol.Server_LinkDiscordUser w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_LinkDiscordUser w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_UnlinkDiscordUser w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_UnlinkDiscordUser w3_x0

        Evergreen.V74.AtChat.Protocol.Server_DiscordChannelCreated w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 w3_x7 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordChannelCreated w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 w3_x7

        Evergreen.V74.AtChat.Protocol.Server_DiscordDmChannelCreated w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordDmChannelCreated w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_DiscordDmChannelRecipientRemoved w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordDmChannelRecipientRemoved w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_DiscordNeedsAuthAgain w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordNeedsAuthAgain w3_x0

        Evergreen.V74.AtChat.Protocol.Server_DiscordUserLoadingDataIsDone w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordUserLoadingDataIsDone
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
                            , discordUsers = w3_r2.discordUsers
                            , markEverythingAsViewed = w3_r2.markEverythingAsViewed
                            }
                        )
                        w3_x1
                    )
                )

        Evergreen.V74.AtChat.Protocol.Server_StartReloadingDiscordUser w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_StartReloadingDiscordUser w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_LoadingDiscordChannelChanged w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_LoadingDiscordChannelChanged
                w3_x0
                (Maybe.map (migrate_AtChat_LocalState_LoadingDiscordChannel identity) w3_x1)

        Evergreen.V74.AtChat.Protocol.Server_LoadAdminData w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_LoadAdminData (migrate_AtChat_Pages_Admin_InitAdminData w3_x0)

        Evergreen.V74.AtChat.Protocol.Server_NewLog w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_NewLog w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_BackupGenerated w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_BackupGenerated (migrate_AtChat_LocalState_LastBackup w3_x0)

        Evergreen.V74.AtChat.Protocol.Server_GotGuildMessageEmbed w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_GotGuildMessageEmbed w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_GotDmMessageEmbed w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_GotDmMessageEmbed w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Server_GotDiscordGuildMessageEmbed w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_GotDiscordGuildMessageEmbed w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_GotDiscordDmMessageEmbed w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_GotDiscordDmMessageEmbed w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Server_DiscordGuildJoinedOrCreated w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordGuildJoinedOrCreated
                w3_x0
                w3_x1
                (migrate_AtChat_LocalState_DiscordFrontendGuild w3_x2)

        Evergreen.V74.AtChat.Protocol.Server_DiscordGuildLeftOrDeleted w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordGuildLeftOrDeleted w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_DiscordUpdateChannel w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordUpdateChannel w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6

        Evergreen.V74.AtChat.Protocol.Server_DiscordChannelDeleted w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordChannelDeleted w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_DiscordUpdateCategory w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordUpdateCategory
                w3_x0
                w3_x1
                (migrate_AtChat_LocalState_DiscordCategory w3_x2)

        Evergreen.V74.AtChat.Protocol.Server_DiscordCategoryDeleted w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordCategoryDeleted w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_DiscordUpdateGuild w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordUpdateGuild
                w3_x0
                w3_x1
                w3_x2
                (SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordRole) w3_x3)

        Evergreen.V74.AtChat.Protocol.Server_DiscordUpdateRole w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordUpdateRole
                w3_x0
                w3_x1
                (migrate_AtChat_LocalState_DiscordRole w3_x2)

        Evergreen.V74.AtChat.Protocol.Server_DiscordUpdateGuildCustomEmojis w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordUpdateGuildCustomEmojis w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_UpdateDiscordMembers w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_UpdateDiscordMembers w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_DiscordGuildMemberJoined w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordGuildMemberJoined w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5

        Evergreen.V74.AtChat.Protocol.Server_LinkedDiscordUserStickersLoaded w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_LinkedDiscordUserStickersLoaded w3_x0

        Evergreen.V74.AtChat.Protocol.Server_LinkedDiscordUserCustomEmojisLoaded w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_LinkedDiscordUserCustomEmojisLoaded w3_x0

        Evergreen.V74.AtChat.Protocol.Server_VoiceChatChange w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_VoiceChatChange w3_x0

        Evergreen.V74.AtChat.Protocol.Server_Game w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_Game w3_x0 w3_x1 (migrate_AtChat_Game_LocalChange w3_x2)

        Evergreen.V74.AtChat.Protocol.Server_Drawing w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_Drawing w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_SetMuteChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_SetMuteChannel w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Server_SetMuteThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_SetMuteThread w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_SetMuteDiscordChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_SetMuteDiscordChannel w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Server_SetMuteDiscordThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_SetMuteDiscordThread w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_SetMuteGuild w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_SetMuteGuild w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_SetGuildOrder w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_SetGuildOrder w3_x0

        Evergreen.V74.AtChat.Protocol.Server_SetMuteDiscordGuild w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_SetMuteDiscordGuild w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_SetMuteSlackWorkspace w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_SetMuteSlackWorkspace w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_SetMuteSlackChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_SetMuteSlackChannel w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Server_SetMuteSlackThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Protocol.Server_SetMuteSlackThread w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Protocol.Server_SetMuteDiscordDm w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_SetMuteDiscordDm w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_SetMuteSlackDm w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_SetMuteSlackDm w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_SetMuteSlackDmThread w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_SetMuteSlackDmThread w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Protocol.Server_DiscordAvatarsLoaded w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_DiscordAvatarsLoaded w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_E2eeRequested w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_E2eeRequested w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_E2eeRequestCancelled w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_E2eeRequestCancelled w3_x0

        Evergreen.V74.AtChat.Protocol.Server_E2eeRequestDeclined w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_E2eeRequestDeclined w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_E2eeAccepted w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_E2eeAccepted w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_SetPublicKey w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Protocol.Server_SetPublicKey w3_x0 w3_x1

        Evergreen.V74.AtChat.Protocol.Server_SendEncryptedMessage w3_x0 ->
            Evergreen.V75.AtChat.Protocol.Server_SendEncryptedMessage
                ((\w3_r1 ->
                    { senderId = w3_r1.senderId
                    , sender = migrate_AtChat_User_FrontendUser w3_r1.sender
                    , sentAt = w3_r1.sentAt
                    , id = w3_r1.id
                    , content = w3_r1.content
                    , threadRoute = w3_r1.threadRoute
                    , fileHashes = w3_r1.fileHashes
                    , repliedToData = migrate_AtChat_Protocol_RepliedToData w3_r1.repliedToData
                    }
                 )
                    w3_x0
                )

        Evergreen.V74.AtChat.Protocol.Server_SendEncryptedEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V75.AtChat.Protocol.Server_SendEncryptedEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5

        Evergreen.V74.AtChat.Protocol.Server_DisableE2ee w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Protocol.Server_DisableE2ee w3_x0 w3_x1 w3_x2


migrate_VectorEditor_Shape_Modifier :
    Evergreen.V74.VectorEditor.Shape.Modifier
    -> Evergreen.V75.VectorEditor.Shape.Modifier
migrate_VectorEditor_Shape_Modifier old =
    { enabled = old.enabled
    , kind = migrate_VectorEditor_Shape_ModifierKind old.kind
    }


migrate_VectorEditor_Shape_Node : Evergreen.V74.VectorEditor.Shape.Node -> Evergreen.V75.VectorEditor.Shape.Node
migrate_VectorEditor_Shape_Node old =
    { position = old.position
    , handlePrevious = old.handlePrevious
    , handleNext = old.handleNext
    }


migrate_AtChat_UploadState : Evergreen.V74.AtChat.UploadState -> Evergreen.V75.AtChat.UploadState
migrate_AtChat_UploadState old =
    case old of
        Evergreen.V74.AtChat.Encrypting ->
            Evergreen.V75.AtChat.Encrypting

        Evergreen.V74.AtChat.Uploading ->
            Evergreen.V75.AtChat.Uploading

        Evergreen.V74.AtChat.Uploaded w3_x0 ->
            Evergreen.V75.AtChat.Uploaded w3_x0

        Evergreen.V74.AtChat.UploadFailed w3_x0 ->
            Evergreen.V75.AtChat.UploadFailed w3_x0


migrate_AtChat_DmChannel_E2eeStatus :
    Evergreen.V65.AtChat.DmChannel.E2eeStatus
    -> Evergreen.V75.AtChat.DmChannel.E2eeStatus
migrate_AtChat_DmChannel_E2eeStatus old =
    case old of
        Evergreen.V65.AtChat.DmChannel.E2eeDisabled w3_x0 ->
            Evergreen.V75.AtChat.DmChannel.E2eeDisabled w3_x0

        Evergreen.V65.AtChat.DmChannel.E2eeRequestedBy w3_x0 ->
            Evergreen.V75.AtChat.DmChannel.E2eeRequestedBy w3_x0

        Evergreen.V65.AtChat.DmChannel.E2eeDeclinedBy w3_x0 ->
            Evergreen.V75.AtChat.DmChannel.E2eeDeclinedBy w3_x0

        Evergreen.V65.AtChat.DmChannel.E2eeEnabled w3_x0 ->
            Evergreen.V75.AtChat.DmChannel.E2eeEnabled (migrate_AtChat_DmChannel_E2eeEnabledData w3_x0)


migrate_AtChat_Game_MatchData : Evergreen.V65.AtChat.Game.MatchData -> Evergreen.V75.AtChat.Game.MatchData
migrate_AtChat_Game_MatchData old =
    case old of
        Evergreen.V65.AtChat.Game.MatchData w3_x0 ->
            Evergreen.V75.AtChat.Game.MatchData
                ((\w3_r1 -> { data = migrate_AtChat_Game_FrontendGameData w3_r1.data, publicLink = w3_r1.publicLink })
                    w3_x0
                )

        Evergreen.V65.AtChat.Game.MatchNotLoaded w3_x0 ->
            Evergreen.V75.AtChat.Game.MatchNotLoaded w3_x0


migrate_AtChat_LocalState_AdminData :
    Evergreen.V74.AtChat.LocalState.AdminData
    -> Evergreen.V75.AtChat.LocalState.AdminData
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
    , orphanedFiles = migrate_AtChat_LocalState_AdminDataStatus identity old.orphanedFiles
    , deleteOrphanedFiles = migrate_AtChat_LocalState_DeleteOrphanedFilesStatus old.deleteOrphanedFiles
    , sessions = migrate_AtChat_LocalState_AdminDataStatus identity old.sessions
    , wordSpellingGameEnglish = migrate_AtChat_LocalState_WordSpellingGameStatus old.wordSpellingGameEnglish
    , wordSpellingGameSwedish = migrate_AtChat_LocalState_WordSpellingGameStatus old.wordSpellingGameSwedish
    , seqDictWorks = old.seqDictWorks
    }


migrate_AtChat_LocalState_DiscordCategory :
    Evergreen.V74.AtChat.LocalState.DiscordCategory
    -> Evergreen.V75.AtChat.LocalState.DiscordCategory
migrate_AtChat_LocalState_DiscordCategory old =
    { name = old.name
    , position = old.position
    }


migrate_AtChat_LocalState_DiscordFrontendChannel :
    Evergreen.V74.AtChat.LocalState.DiscordFrontendChannel
    -> Evergreen.V75.AtChat.LocalState.DiscordFrontendChannel
migrate_AtChat_LocalState_DiscordFrontendChannel old =
    { name = old.name
    , description = old.description
    , isForum = old.isForum
    , messages = old.messages
    , visibleMessages = old.visibleMessages
    , threads = old.threads
    , dateDividerDrawings = old.dateDividerDrawings
    , permissionOverwrites = old.permissionOverwrites
    , position = old.position
    , parentId = old.parentId
    }


migrate_AtChat_LocalState_DiscordRole :
    Evergreen.V74.AtChat.LocalState.DiscordRole
    -> Evergreen.V75.AtChat.LocalState.DiscordRole
migrate_AtChat_LocalState_DiscordRole old =
    { name = old.name
    , description = old.description
    , permissions = old.permissions
    }


migrate_AtChat_LocalState_FrontendChannel :
    Evergreen.V74.AtChat.LocalState.FrontendChannel
    -> Evergreen.V75.AtChat.LocalState.FrontendChannel
migrate_AtChat_LocalState_FrontendChannel old =
    { createdAt = old.createdAt
    , createdBy = old.createdBy
    , name = old.name
    , description = old.description
    , messages = old.messages
    , visibleMessages = old.visibleMessages
    , isArchived = Maybe.map migrate_AtChat_LocalState_Archived old.isArchived
    , threads = old.threads
    , dateDividerDrawings = old.dateDividerDrawings
    , games = SeqDict.map (\_ -> migrate_AtChat_Game_MatchData) old.games
    }


migrate_AtChat_LocalState_GuildMember :
    Evergreen.V74.AtChat.LocalState.GuildMember
    -> Evergreen.V75.AtChat.LocalState.GuildMember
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


migrate_AtChat_LocalState_SlackFrontendChannel :
    Evergreen.V74.AtChat.LocalState.SlackFrontendChannel
    -> Evergreen.V75.AtChat.LocalState.SlackFrontendChannel
migrate_AtChat_LocalState_SlackFrontendChannel old =
    { name = old.name
    , isPrivate = old.isPrivate
    , messages = old.messages
    , visibleMessages = old.visibleMessages
    , threads = old.threads
    }


migrate_AtChat_User_FrontendCurrentUser :
    Evergreen.V65.AtChat.User.FrontendCurrentUser
    -> Evergreen.V75.AtChat.User.FrontendCurrentUser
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
    , icon = old.icon
    , notifyOnAllMessages = old.notifyOnAllMessages
    , discordNotifyOnAllMessages = old.discordNotifyOnAllMessages
    , slackNotifyOnAllMessages = old.slackNotifyOnAllMessages
    , directMentions =
        SeqDict.map
            (\_ -> migrate_NonemptyDict_NonemptyDict identity migrate_OneOrGreater_OneOrGreater)
            old.directMentions
    , discordDirectMentions =
        SeqDict.map
            (\_ -> migrate_NonemptyDict_NonemptyDict identity migrate_OneOrGreater_OneOrGreater)
            old.discordDirectMentions
    , slackDirectMentions =
        SeqDict.map
            (\_ -> migrate_NonemptyDict_NonemptyDict identity migrate_OneOrGreater_OneOrGreater)
            old.slackDirectMentions
    , lastPushNotification = old.lastPushNotification
    , linkDiscordAcknowledgementIsChecked = old.linkDiscordAcknowledgementIsChecked
    , linkSlackAcknowledgementIsChecked = old.linkSlackAcknowledgementIsChecked
    , domainWhitelist = old.domainWhitelist
    , emojiConfig = old.emojiConfig
    , availableStickers = old.availableStickers
    , availableCustomEmojis = old.availableCustomEmojis
    , muteSettings = old.muteSettings
    , publicKey = old.publicKey
    , e2eeRisksAccepted = old.e2eeRisksAccepted
    , deleteAccountAt = old.deleteAccountAt
    , guildOrder = old.guildOrder
    }


migrate_AtChat_User_FrontendUser : Evergreen.V65.AtChat.User.FrontendUser -> Evergreen.V75.AtChat.User.FrontendUser
migrate_AtChat_User_FrontendUser old =
    { name = old.name
    , color = old.color
    , icon = old.icon
    , publicKey = old.publicKey
    }


migrate_AtChat_DmChannel_LoadedMessages :
    Evergreen.V65.AtChat.DmChannel.LoadedMessages
    -> Evergreen.V75.AtChat.DmChannel.LoadedMessages
migrate_AtChat_DmChannel_LoadedMessages old =
    { messages = old.messages
    , repliedToMatches = SeqDict.map (\_ -> migrate_AtChat_Game_LoadedMatch) old.repliedToMatches
    }


migrate_AtChat_Game_LocalChange : Evergreen.V65.AtChat.Game.LocalChange -> Evergreen.V75.AtChat.Game.LocalChange
migrate_AtChat_Game_LocalChange old =
    case old of
        Evergreen.V65.AtChat.Game.CreatePublicLink w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Game.CreatePublicLink w3_x0 w3_x1

        Evergreen.V65.AtChat.Game.LoadMatch w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Game.LoadMatch
                w3_x0
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_Game_LoadedMatch w3_x1)

        Evergreen.V65.AtChat.Game.LocalChange_Go w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Game.LocalChange_Go w3_x0 w3_x1

        Evergreen.V65.AtChat.Game.LocalChange_WordSpellingGame w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Game.LocalChange_WordSpellingGame
                w3_x0
                (migrate_AtChat_WordSpellingGame_LocalChange w3_x1)

        Evergreen.V65.AtChat.Game.LocalChange_SheepGame w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Game.LocalChange_SheepGame w3_x0 w3_x1


migrate_AtChat_Pages_Admin_AdminChange :
    Evergreen.V74.AtChat.Pages.Admin.AdminChange
    -> Evergreen.V75.AtChat.Pages.Admin.AdminChange
migrate_AtChat_Pages_Admin_AdminChange old =
    case old of
        Evergreen.V74.AtChat.Pages.Admin.ChangeUsers w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.ChangeUsers
                ((\w3_r1 ->
                    { time = w3_r1.time
                    , changedUsers = SeqDict.map (\_ -> migrate_AtChat_Pages_Admin_EditedBackendUser) w3_r1.changedUsers
                    , newUsers = Array.map migrate_AtChat_Pages_Admin_EditedBackendUser w3_r1.newUsers
                    , deletedUsers = w3_r1.deletedUsers
                    }
                 )
                    w3_x0
                )

        Evergreen.V74.AtChat.Pages.Admin.LogPageChanged w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Pages.Admin.LogPageChanged
                w3_x0
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (Array.map migrate_AtChat_LocalState_LogWithTime)
                    w3_x1
                )

        Evergreen.V74.AtChat.Pages.Admin.LoadUsers w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.LoadUsers
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (migrate_NonemptyDict_NonemptyDict identity migrate_AtChat_User_BackendUser)
                    w3_x0
                )

        Evergreen.V74.AtChat.Pages.Admin.LoadGuilds w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.LoadGuilds
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_Guild))
                    w3_x0
                )

        Evergreen.V74.AtChat.Pages.Admin.LoadDeletedGuilds w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.LoadDeletedGuilds
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DeletedGuild))
                    w3_x0
                )

        Evergreen.V74.AtChat.Pages.Admin.LoadDmChannels w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.LoadDmChannels
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DmChannel))
                    w3_x0
                )

        Evergreen.V74.AtChat.Pages.Admin.LoadDiscordGuilds w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.LoadDiscordGuilds
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DiscordGuild))
                    w3_x0
                )

        Evergreen.V74.AtChat.Pages.Admin.LoadDiscordDmChannels w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.LoadDiscordDmChannels
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DiscordDmChannel))
                    w3_x0
                )

        Evergreen.V74.AtChat.Pages.Admin.LoadDiscordUsers w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.LoadDiscordUsers
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordUserData_ForAdmin))
                    w3_x0
                )

        Evergreen.V74.AtChat.Pages.Admin.LoadSlackWorkspaces w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.LoadSlackWorkspaces
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_SlackWorkspace))
                    w3_x0
                )

        Evergreen.V74.AtChat.Pages.Admin.LoadSlackDmChannels w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.LoadSlackDmChannels
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_SlackDmChannel))
                    w3_x0
                )

        Evergreen.V74.AtChat.Pages.Admin.LoadSessions w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.LoadSessions w3_x0

        Evergreen.V74.AtChat.Pages.Admin.LoadWebsocketCloseEvents w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.LoadWebsocketCloseEvents
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (Array.map migrate_AtChat_LocalState_WebsocketClosedEvent)
                    w3_x0
                )

        Evergreen.V74.AtChat.Pages.Admin.LoadOrphanedFiles w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.LoadOrphanedFiles w3_x0

        Evergreen.V74.AtChat.Pages.Admin.LoadToBackendLogs w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.LoadToBackendLogs w3_x0

        Evergreen.V74.AtChat.Pages.Admin.LoadBackendMsgLogs w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.LoadBackendMsgLogs w3_x0

        Evergreen.V74.AtChat.Pages.Admin.SetEmailNotificationsEnabled w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.SetEmailNotificationsEnabled w3_x0

        Evergreen.V74.AtChat.Pages.Admin.SetSignupsEnabled w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.SetSignupsEnabled w3_x0

        Evergreen.V74.AtChat.Pages.Admin.SetDiscordLinkingEnabled w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.SetDiscordLinkingEnabled w3_x0

        Evergreen.V74.AtChat.Pages.Admin.SetDiscordLinkLimit w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.SetDiscordLinkLimit w3_x0

        Evergreen.V74.AtChat.Pages.Admin.SetSlackLinkingEnabled w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.SetSlackLinkingEnabled w3_x0

        Evergreen.V74.AtChat.Pages.Admin.SetSlackLinkLimit w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.SetSlackLinkLimit w3_x0

        Evergreen.V74.AtChat.Pages.Admin.SetPrivateVapidKey w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.SetPrivateVapidKey (migrate_AtChat_LocalState_PrivateVapidKey w3_x0)

        Evergreen.V74.AtChat.Pages.Admin.SetPublicVapidKey w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.SetPublicVapidKey w3_x0

        Evergreen.V74.AtChat.Pages.Admin.SetOpenRouterKey w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.SetOpenRouterKey w3_x0

        Evergreen.V74.AtChat.Pages.Admin.SetNotifyAdminsToken w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.SetNotifyAdminsToken w3_x0

        Evergreen.V74.AtChat.Pages.Admin.SetNotifyAdminsBotUserId w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.SetNotifyAdminsBotUserId w3_x0

        Evergreen.V74.AtChat.Pages.Admin.SetPostmarkKey w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.SetPostmarkKey w3_x0

        Evergreen.V74.AtChat.Pages.Admin.DeleteDiscordDmChannel w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.DeleteDiscordDmChannel w3_x0

        Evergreen.V74.AtChat.Pages.Admin.DeleteDiscordGuild w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.DeleteDiscordGuild w3_x0

        Evergreen.V74.AtChat.Pages.Admin.DeleteSlackWorkspace w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.DeleteSlackWorkspace w3_x0

        Evergreen.V74.AtChat.Pages.Admin.DeleteSlackDmChannel w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.DeleteSlackDmChannel w3_x0

        Evergreen.V74.AtChat.Pages.Admin.DeleteGuild w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.DeleteGuild w3_x0

        Evergreen.V74.AtChat.Pages.Admin.RestoreGuild w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.RestoreGuild w3_x0

        Evergreen.V74.AtChat.Pages.Admin.StartReloadingDiscordGuildChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.Pages.Admin.StartReloadingDiscordGuildChannel w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V74.AtChat.Pages.Admin.StartReloadingDiscordDmChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Pages.Admin.StartReloadingDiscordDmChannel w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Pages.Admin.ReloadDiscordGuild w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Pages.Admin.ReloadDiscordGuild w3_x0 w3_x1 w3_x2

        Evergreen.V74.AtChat.Pages.Admin.DisconnectClient w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Pages.Admin.DisconnectClient w3_x0 w3_x1

        Evergreen.V74.AtChat.Pages.Admin.DeleteSession w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.DeleteSession w3_x0

        Evergreen.V74.AtChat.Pages.Admin.RegenerateServerSecret w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.RegenerateServerSecret w3_x0

        Evergreen.V74.AtChat.Pages.Admin.DeleteOrphanedFiles w3_x0 ->
            Evergreen.V75.AtChat.Pages.Admin.DeleteOrphanedFiles w3_x0


migrate_AtChat_Protocol_ChannelDataToDecrypt :
    Evergreen.V74.AtChat.Protocol.ChannelDataToDecrypt
    -> Evergreen.V75.AtChat.Protocol.ChannelDataToDecrypt
migrate_AtChat_Protocol_ChannelDataToDecrypt old =
    { channel = old.channel
    , threads = old.threads
    }


migrate_AtChat_Protocol_ChannelDataToEncrypt :
    Evergreen.V74.AtChat.Protocol.ChannelDataToEncrypt
    -> Evergreen.V75.AtChat.Protocol.ChannelDataToEncrypt
migrate_AtChat_Protocol_ChannelDataToEncrypt old =
    { channel = old.channel
    , threads = old.threads
    }


migrate_AtChat_SetViewing_SetViewing :
    Evergreen.V65.AtChat.SetViewing.SetViewing
    -> Evergreen.V75.AtChat.SetViewing.SetViewing
migrate_AtChat_SetViewing_SetViewing old =
    case old of
        Evergreen.V65.AtChat.SetViewing.ViewDm w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.SetViewing.ViewDm
                w3_x0
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_DmChannel_LoadedMessages w3_x1)

        Evergreen.V65.AtChat.SetViewing.ViewDmThread w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.SetViewing.ViewDmThread w3_x0 w3_x1

        Evergreen.V65.AtChat.SetViewing.ViewDiscordDm w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.SetViewing.ViewDiscordDm w3_x0 w3_x1

        Evergreen.V65.AtChat.SetViewing.ViewChannel w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.SetViewing.ViewChannel
                w3_x0
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_DmChannel_LoadedMessages w3_x1)

        Evergreen.V65.AtChat.SetViewing.ViewChannelThread w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.SetViewing.ViewChannelThread w3_x0 w3_x1

        Evergreen.V65.AtChat.SetViewing.ViewDiscordChannel w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.SetViewing.ViewDiscordChannel w3_x0 w3_x1

        Evergreen.V65.AtChat.SetViewing.ViewDiscordChannelThread w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.SetViewing.ViewDiscordChannelThread w3_x0 w3_x1

        Evergreen.V65.AtChat.SetViewing.ViewSlackChannel w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.SetViewing.ViewSlackChannel w3_x0 w3_x1

        Evergreen.V65.AtChat.SetViewing.ViewSlackDm w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.SetViewing.ViewSlackDm w3_x0 w3_x1

        Evergreen.V65.AtChat.SetViewing.ViewSlackChannelThread w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.SetViewing.ViewSlackChannelThread w3_x0 w3_x1

        Evergreen.V65.AtChat.SetViewing.ViewSlackDmThread w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.SetViewing.ViewSlackDmThread w3_x0 w3_x1

        Evergreen.V65.AtChat.SetViewing.StopViewingChannel ->
            Evergreen.V75.AtChat.SetViewing.StopViewingChannel

        Evergreen.V65.AtChat.SetViewing.ViewOverview w3_x0 ->
            Evergreen.V75.AtChat.SetViewing.ViewOverview w3_x0


migrate_AtChat_User_DeletedMessageVisibility :
    Evergreen.V65.AtChat.User.DeletedMessageVisibility
    -> Evergreen.V75.AtChat.User.DeletedMessageVisibility
migrate_AtChat_User_DeletedMessageVisibility old =
    case old of
        Evergreen.V65.AtChat.User.ShowDeletedMessages ->
            Evergreen.V75.AtChat.User.ShowDeletedMessages

        Evergreen.V65.AtChat.User.HideDeletedMessages ->
            Evergreen.V75.AtChat.User.HideDeletedMessages


migrate_AtChat_User_EmailNotifications :
    Evergreen.V65.AtChat.User.EmailNotifications
    -> Evergreen.V75.AtChat.User.EmailNotifications
migrate_AtChat_User_EmailNotifications old =
    case old of
        Evergreen.V65.AtChat.User.NeverNotifyMe ->
            Evergreen.V75.AtChat.User.NeverNotifyMe

        Evergreen.V65.AtChat.User.NotifyMeWhenMentioned ->
            Evergreen.V75.AtChat.User.NotifyMeWhenMentioned


migrate_AtChat_User_EmbedVisibility :
    Evergreen.V65.AtChat.User.EmbedVisibility
    -> Evergreen.V75.AtChat.User.EmbedVisibility
migrate_AtChat_User_EmbedVisibility old =
    case old of
        Evergreen.V65.AtChat.User.ShowEmbeds ->
            Evergreen.V75.AtChat.User.ShowEmbeds

        Evergreen.V65.AtChat.User.HideEmbeds ->
            Evergreen.V75.AtChat.User.HideEmbeds


migrate_AtChat_User_NotificationLevel :
    Evergreen.V65.AtChat.User.NotificationLevel
    -> Evergreen.V75.AtChat.User.NotificationLevel
migrate_AtChat_User_NotificationLevel old =
    case old of
        Evergreen.V65.AtChat.User.NotifyOnEveryMessage ->
            Evergreen.V75.AtChat.User.NotifyOnEveryMessage

        Evergreen.V65.AtChat.User.NotifyOnMention ->
            Evergreen.V75.AtChat.User.NotifyOnMention


migrate_AtChat_UserSession_ToBeFilledInByBackend :
    (old_a -> new_a)
    -> Evergreen.V65.AtChat.UserSession.ToBeFilledInByBackend old_a
    -> Evergreen.V65.AtChat.UserSession.ToBeFilledInByBackend new_a
migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_a old =
    case old of
        Evergreen.V65.AtChat.UserSession.EmptyPlaceholder ->
            Evergreen.V65.AtChat.UserSession.EmptyPlaceholder

        Evergreen.V65.AtChat.UserSession.FilledInByBackend w3_x0 ->
            Evergreen.V65.AtChat.UserSession.FilledInByBackend (migrate_a w3_x0)


migrate_AtChat_LocalState_LastBackup :
    Evergreen.V74.AtChat.LocalState.LastBackup
    -> Evergreen.V75.AtChat.LocalState.LastBackup
migrate_AtChat_LocalState_LastBackup old =
    { createdAt = old.createdAt
    , contents = migrate_AtChat_LocalState_BackupContents old.contents
    }


migrate_AtChat_LocalState_LoadingDiscordChannel :
    (old_messages -> new_messages)
    -> Evergreen.V74.AtChat.LocalState.LoadingDiscordChannel old_messages
    -> Evergreen.V75.AtChat.LocalState.LoadingDiscordChannel new_messages
migrate_AtChat_LocalState_LoadingDiscordChannel migrate_messages old =
    case old of
        Evergreen.V74.AtChat.LocalState.LoadingDiscordDmChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.LocalState.LoadingDiscordDmChannel
                w3_x0
                w3_x1
                (migrate_AtChat_LocalState_LoadingDiscordChannelStep migrate_messages w3_x2)

        Evergreen.V74.AtChat.LocalState.LoadingDiscordGuildChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.LocalState.LoadingDiscordGuildChannel
                w3_x0
                w3_x1
                w3_x2
                (migrate_AtChat_LocalState_LoadingDiscordChannelStep migrate_messages w3_x3)


migrate_AtChat_Pages_Admin_InitAdminData :
    Evergreen.V74.AtChat.Pages.Admin.InitAdminData
    -> Evergreen.V75.AtChat.Pages.Admin.InitAdminData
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
    Evergreen.V74.AtChat.Protocol.RepliedToData
    -> Evergreen.V75.AtChat.Protocol.RepliedToData
migrate_AtChat_Protocol_RepliedToData old =
    case old of
        Evergreen.V74.AtChat.Protocol.NoReplyData ->
            Evergreen.V75.AtChat.Protocol.NoReplyData

        Evergreen.V74.AtChat.Protocol.RepliedToMessage w3_x0 ->
            Evergreen.V75.AtChat.Protocol.RepliedToMessage w3_x0

        Evergreen.V74.AtChat.Protocol.RepliedToThreadMessage w3_x0 ->
            Evergreen.V75.AtChat.Protocol.RepliedToThreadMessage w3_x0

        Evergreen.V74.AtChat.Protocol.RepliedToGame w3_x0 ->
            Evergreen.V75.AtChat.Protocol.RepliedToGame (migrate_AtChat_Game_LoadedMatch w3_x0)


migrate_VectorEditor_Shape_ModifierKind :
    Evergreen.V74.VectorEditor.Shape.ModifierKind
    -> Evergreen.V75.VectorEditor.Shape.ModifierKind
migrate_VectorEditor_Shape_ModifierKind old =
    case old of
        Evergreen.V74.VectorEditor.Shape.Mirror w3_x0 ->
            Evergreen.V75.VectorEditor.Shape.Mirror (migrate_VectorEditor_Shape_MirrorLine w3_x0)

        Evergreen.V74.VectorEditor.Shape.Copy w3_x0 ->
            Evergreen.V75.VectorEditor.Shape.Copy
                ((\w3_r1 -> { copies = migrate_OneOrGreater_OneOrGreater w3_r1.copies, offset = w3_r1.offset }) w3_x0)


migrate_AtChat_DmChannel_E2eeEnabledData :
    Evergreen.V65.AtChat.DmChannel.E2eeEnabledData
    -> Evergreen.V75.AtChat.DmChannel.E2eeEnabledData
migrate_AtChat_DmChannel_E2eeEnabledData old =
    { enabledAt = old.enabledAt
    , requestedBy = old.requestedBy
    }


migrate_AtChat_Game_FrontendGameData :
    Evergreen.V65.AtChat.Game.FrontendGameData
    -> Evergreen.V75.AtChat.Game.FrontendGameData
migrate_AtChat_Game_FrontendGameData old =
    case old of
        Evergreen.V65.AtChat.Game.FrontendGameData_Go w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Game.FrontendGameData_Go w3_x0 w3_x1 w3_x2

        Evergreen.V65.AtChat.Game.FrontendGameData_WordSpellingGame w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Game.FrontendGameData_WordSpellingGame
                (migrate_AtChat_WordSpellingGame_ValidatedSetup w3_x0)
                (Array.map migrate_AtChat_WordSpellingGame_ActionWithTime w3_x1)
                (migrate_AtChat_WordSpellingGame_Shared w3_x2)

        Evergreen.V65.AtChat.Game.FrontendGameData_SheepGame w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Game.FrontendGameData_SheepGame w3_x0 w3_x1 w3_x2


migrate_AtChat_LocalState_AdminDataStatus :
    (old_a -> new_a)
    -> Evergreen.V74.AtChat.LocalState.AdminDataStatus old_a
    -> Evergreen.V75.AtChat.LocalState.AdminDataStatus new_a
migrate_AtChat_LocalState_AdminDataStatus migrate_a old =
    case old of
        Evergreen.V74.AtChat.LocalState.AdminDataNotLoaded ->
            Evergreen.V75.AtChat.LocalState.AdminDataNotLoaded

        Evergreen.V74.AtChat.LocalState.AdminDataLoading ->
            Evergreen.V75.AtChat.LocalState.AdminDataLoading

        Evergreen.V74.AtChat.LocalState.AdminDataLoaded w3_x0 ->
            Evergreen.V75.AtChat.LocalState.AdminDataLoaded (migrate_a w3_x0)


migrate_AtChat_LocalState_AdminData_DeletedGuild :
    Evergreen.V74.AtChat.LocalState.AdminData_DeletedGuild
    -> Evergreen.V75.AtChat.LocalState.AdminData_DeletedGuild
migrate_AtChat_LocalState_AdminData_DeletedGuild old =
    { name = old.name
    , owner = old.owner
    , memberCount = old.memberCount
    , deletedAt = old.deletedAt
    }


migrate_AtChat_LocalState_AdminData_DiscordDmChannel :
    Evergreen.V74.AtChat.LocalState.AdminData_DiscordDmChannel
    -> Evergreen.V75.AtChat.LocalState.AdminData_DiscordDmChannel
migrate_AtChat_LocalState_AdminData_DiscordDmChannel old =
    { members = old.members
    , messageCount = old.messageCount
    , firstMessage = old.firstMessage
    }


migrate_AtChat_LocalState_AdminData_DiscordGuild :
    Evergreen.V74.AtChat.LocalState.AdminData_DiscordGuild
    -> Evergreen.V75.AtChat.LocalState.AdminData_DiscordGuild
migrate_AtChat_LocalState_AdminData_DiscordGuild old =
    { name = old.name
    , channels = SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DiscordChannel) old.channels
    , membersAndOwner = old.membersAndOwner
    , roles = SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordRole) old.roles
    }


migrate_AtChat_LocalState_AdminData_DmChannel :
    Evergreen.V74.AtChat.LocalState.AdminData_DmChannel
    -> Evergreen.V75.AtChat.LocalState.AdminData_DmChannel
migrate_AtChat_LocalState_AdminData_DmChannel old =
    { messageCount = old.messageCount
    , threadCount = old.threadCount
    }


migrate_AtChat_LocalState_AdminData_Guild :
    Evergreen.V74.AtChat.LocalState.AdminData_Guild
    -> Evergreen.V75.AtChat.LocalState.AdminData_Guild
migrate_AtChat_LocalState_AdminData_Guild old =
    { name = old.name
    , channels = SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_GuildChannel) old.channels
    , memberCount = old.memberCount
    , owner = old.owner
    }


migrate_AtChat_LocalState_AdminData_SlackDmChannel :
    Evergreen.V74.AtChat.LocalState.AdminData_SlackDmChannel
    -> Evergreen.V75.AtChat.LocalState.AdminData_SlackDmChannel
migrate_AtChat_LocalState_AdminData_SlackDmChannel old =
    { teamId = old.teamId
    , members = old.members
    , messageCount = old.messageCount
    , firstMessage = old.firstMessage
    }


migrate_AtChat_LocalState_AdminData_SlackWorkspace :
    Evergreen.V74.AtChat.LocalState.AdminData_SlackWorkspace
    -> Evergreen.V75.AtChat.LocalState.AdminData_SlackWorkspace
migrate_AtChat_LocalState_AdminData_SlackWorkspace old =
    { name = old.name
    , domain = old.domain
    , channels = old.channels
    , linkedUsers = old.linkedUsers
    , userCount = old.userCount
    }


migrate_AtChat_LocalState_ConnectionData :
    Evergreen.V74.AtChat.LocalState.ConnectionData
    -> Evergreen.V75.AtChat.LocalState.ConnectionData
migrate_AtChat_LocalState_ConnectionData old =
    { lastRequest = migrate_AtChat_LocalState_LastRequest old.lastRequest
    , call = migrate_AtChat_LocalState_CallStatus old.call
    , remoteCallData = old.remoteCallData
    , currentlyViewing = old.currentlyViewing
    , peerToPeerFiles = old.peerToPeerFiles
    }


migrate_AtChat_LocalState_DeleteOrphanedFilesStatus :
    Evergreen.V74.AtChat.LocalState.DeleteOrphanedFilesStatus
    -> Evergreen.V75.AtChat.LocalState.DeleteOrphanedFilesStatus
migrate_AtChat_LocalState_DeleteOrphanedFilesStatus old =
    case old of
        Evergreen.V74.AtChat.LocalState.NotDeletingOrphanedFiles ->
            Evergreen.V75.AtChat.LocalState.NotDeletingOrphanedFiles

        Evergreen.V74.AtChat.LocalState.DeletingOrphanedFiles ->
            Evergreen.V75.AtChat.LocalState.DeletingOrphanedFiles

        Evergreen.V74.AtChat.LocalState.DeletingOrphanedFilesFailed w3_x0 ->
            Evergreen.V75.AtChat.LocalState.DeletingOrphanedFilesFailed w3_x0


migrate_AtChat_LocalState_DiscordUserData_ForAdmin :
    Evergreen.V74.AtChat.LocalState.DiscordUserData_ForAdmin
    -> Evergreen.V75.AtChat.LocalState.DiscordUserData_ForAdmin
migrate_AtChat_LocalState_DiscordUserData_ForAdmin old =
    case old of
        Evergreen.V74.AtChat.LocalState.BasicData_ForAdmin w3_x0 ->
            Evergreen.V75.AtChat.LocalState.BasicData_ForAdmin w3_x0

        Evergreen.V74.AtChat.LocalState.FullData_ForAdmin w3_x0 ->
            Evergreen.V75.AtChat.LocalState.FullData_ForAdmin
                ((\w3_r1 ->
                    { user = w3_r1.user
                    , linkedTo = w3_r1.linkedTo
                    , icon = w3_r1.icon
                    , linkedAt = w3_r1.linkedAt
                    , isLoadingData = w3_r1.isLoadingData
                    , gateway = migrate_AtChat_LocalState_DiscordGatewayStatus w3_r1.gateway
                    }
                 )
                    w3_x0
                )

        Evergreen.V74.AtChat.LocalState.NeedsAuthAgain_ForAdmin w3_x0 ->
            Evergreen.V75.AtChat.LocalState.NeedsAuthAgain_ForAdmin w3_x0


migrate_AtChat_LocalState_LogWithTime :
    Evergreen.V74.AtChat.LocalState.LogWithTime
    -> Evergreen.V75.AtChat.LocalState.LogWithTime
migrate_AtChat_LocalState_LogWithTime old =
    { time = old.time
    , log = old.log
    }


migrate_AtChat_LocalState_PrivateVapidKey :
    Evergreen.V74.AtChat.LocalState.PrivateVapidKey
    -> Evergreen.V75.AtChat.LocalState.PrivateVapidKey
migrate_AtChat_LocalState_PrivateVapidKey old =
    case old of
        Evergreen.V74.AtChat.LocalState.PrivateVapidKey w3_x0 ->
            Evergreen.V75.AtChat.LocalState.PrivateVapidKey w3_x0


migrate_AtChat_LocalState_ServerSecretStatus :
    Evergreen.V74.AtChat.LocalState.ServerSecretStatus
    -> Evergreen.V75.AtChat.LocalState.ServerSecretStatus
migrate_AtChat_LocalState_ServerSecretStatus old =
    case old of
        Evergreen.V74.AtChat.LocalState.NotBeingRegenerated w3_x0 ->
            Evergreen.V75.AtChat.LocalState.NotBeingRegenerated w3_x0

        Evergreen.V74.AtChat.LocalState.BeingRegenerated ->
            Evergreen.V75.AtChat.LocalState.BeingRegenerated

        Evergreen.V74.AtChat.LocalState.RegenerationFailed w3_x0 ->
            Evergreen.V75.AtChat.LocalState.RegenerationFailed w3_x0


migrate_AtChat_LocalState_WebsocketClosedEvent :
    Evergreen.V74.AtChat.LocalState.WebsocketClosedEvent
    -> Evergreen.V75.AtChat.LocalState.WebsocketClosedEvent
migrate_AtChat_LocalState_WebsocketClosedEvent old =
    case old of
        Evergreen.V74.AtChat.LocalState.WebsocketClosed_CloseAndReopenForUser w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.LocalState.WebsocketClosed_CloseAndReopenForUser w3_x0 w3_x1

        Evergreen.V74.AtChat.LocalState.WebsocketClosed_UnlinkDiscordUser w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.LocalState.WebsocketClosed_UnlinkDiscordUser w3_x0 w3_x1

        Evergreen.V74.AtChat.LocalState.WebsocketClosed_ClosedByBackendForUser w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.LocalState.WebsocketClosed_ClosedByBackendForUser w3_x0 w3_x1

        Evergreen.V74.AtChat.LocalState.WebsocketClosed_ListenCloseEvent w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V75.AtChat.LocalState.WebsocketClosed_ListenCloseEvent w3_x0 w3_x1 w3_x2 w3_x3


migrate_AtChat_LocalState_WordSpellingGameStatus :
    Evergreen.V74.AtChat.LocalState.WordSpellingGameStatus
    -> Evergreen.V75.AtChat.LocalState.WordSpellingGameStatus
migrate_AtChat_LocalState_WordSpellingGameStatus old =
    case old of
        Evergreen.V74.AtChat.LocalState.WordSpellingGameStatus_NotLoaded ->
            Evergreen.V75.AtChat.LocalState.WordSpellingGameStatus_NotLoaded

        Evergreen.V74.AtChat.LocalState.WordSpellingGameStatus_Loading ->
            Evergreen.V75.AtChat.LocalState.WordSpellingGameStatus_Loading

        Evergreen.V74.AtChat.LocalState.WordSpellingGameStatus_Error w3_x0 ->
            Evergreen.V75.AtChat.LocalState.WordSpellingGameStatus_Error w3_x0

        Evergreen.V74.AtChat.LocalState.WordSpellingGameStatus_Loaded ->
            Evergreen.V75.AtChat.LocalState.WordSpellingGameStatus_Loaded


migrate_AtChat_Pagination_Pagination :
    (old_a -> new_a)
    -> Evergreen.V65.AtChat.Pagination.Pagination old_a
    -> Evergreen.V65.AtChat.Pagination.Pagination new_a
migrate_AtChat_Pagination_Pagination migrate_a old =
    { pages = SeqDict.map (\_ -> migrate_AtChat_Pagination_PageStatus migrate_a) old.pages
    , currentPage = old.currentPage
    , previousPage = old.previousPage
    , totalItems = old.totalItems
    }


migrate_AtChat_User_BackendUser : Evergreen.V65.AtChat.User.BackendUser -> Evergreen.V75.AtChat.User.BackendUser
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
    , icon = old.icon
    , notifyOnAllMessages = old.notifyOnAllMessages
    , discordNotifyOnAllMessages = old.discordNotifyOnAllMessages
    , slackNotifyOnAllMessages = old.slackNotifyOnAllMessages
    , directMentions =
        SeqDict.map
            (\_ -> migrate_NonemptyDict_NonemptyDict identity migrate_OneOrGreater_OneOrGreater)
            old.directMentions
    , discordDirectMentions =
        SeqDict.map
            (\_ -> migrate_NonemptyDict_NonemptyDict identity migrate_OneOrGreater_OneOrGreater)
            old.discordDirectMentions
    , slackDirectMentions =
        SeqDict.map
            (\_ -> migrate_NonemptyDict_NonemptyDict identity migrate_OneOrGreater_OneOrGreater)
            old.slackDirectMentions
    , lastPushNotification = old.lastPushNotification
    , linkDiscordAcknowledgementIsChecked = old.linkDiscordAcknowledgementIsChecked
    , linkSlackAcknowledgementIsChecked = old.linkSlackAcknowledgementIsChecked
    , domainWhitelist = old.domainWhitelist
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


migrate_AtChat_LocalState_Archived :
    Evergreen.V74.AtChat.LocalState.Archived
    -> Evergreen.V75.AtChat.LocalState.Archived
migrate_AtChat_LocalState_Archived old =
    { archivedAt = old.archivedAt
    , archivedBy = old.archivedBy
    }


migrate_AtChat_User_LastDmViewed : Evergreen.V65.AtChat.User.LastDmViewed -> Evergreen.V75.AtChat.User.LastDmViewed
migrate_AtChat_User_LastDmViewed old =
    case old of
        Evergreen.V65.AtChat.User.DmChannelLastViewed w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.User.DmChannelLastViewed w3_x0 w3_x1

        Evergreen.V65.AtChat.User.DiscordDmChannelLastViewed w3_x0 ->
            Evergreen.V75.AtChat.User.DiscordDmChannelLastViewed w3_x0

        Evergreen.V65.AtChat.User.NoLastDmViewed ->
            Evergreen.V75.AtChat.User.NoLastDmViewed


migrate_AtChat_Game_LoadedMatch : Evergreen.V65.AtChat.Game.LoadedMatch -> Evergreen.V75.AtChat.Game.LoadedMatch
migrate_AtChat_Game_LoadedMatch old =
    { gameData = migrate_AtChat_Game_BackendGameData old.gameData
    , publicLink = old.publicLink
    }


migrate_AtChat_WordSpellingGame_LocalChange :
    Evergreen.V65.AtChat.WordSpellingGame.LocalChange
    -> Evergreen.V75.AtChat.WordSpellingGame.LocalChange
migrate_AtChat_WordSpellingGame_LocalChange old =
    case old of
        Evergreen.V65.AtChat.WordSpellingGame.StartMatch w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.WordSpellingGame.StartMatch
                w3_x0
                (migrate_AtChat_WordSpellingGame_ValidatedSetup w3_x1)

        Evergreen.V65.AtChat.WordSpellingGame.Action w3_x0 ->
            Evergreen.V75.AtChat.WordSpellingGame.Action (migrate_AtChat_WordSpellingGame_ActionWithTime w3_x0)


migrate_AtChat_Pages_Admin_EditedBackendUser :
    Evergreen.V74.AtChat.Pages.Admin.EditedBackendUser
    -> Evergreen.V75.AtChat.Pages.Admin.EditedBackendUser
migrate_AtChat_Pages_Admin_EditedBackendUser old =
    { name = old.name
    , email = old.email
    , isAdmin = old.isAdmin
    , createdAt = old.createdAt
    , deleteAccountAt = old.deleteAccountAt
    }


migrate_AtChat_LocalState_BackupContents :
    Evergreen.V74.AtChat.LocalState.BackupContents
    -> Evergreen.V75.AtChat.LocalState.BackupContents
migrate_AtChat_LocalState_BackupContents old =
    case old of
        Evergreen.V74.AtChat.LocalState.FullBackup ->
            Evergreen.V75.AtChat.LocalState.FullBackup

        Evergreen.V74.AtChat.LocalState.SubsetBackup ->
            Evergreen.V75.AtChat.LocalState.SubsetBackup


migrate_AtChat_LocalState_LoadingDiscordChannelStep :
    (old_messages -> new_messages)
    -> Evergreen.V74.AtChat.LocalState.LoadingDiscordChannelStep old_messages
    -> Evergreen.V75.AtChat.LocalState.LoadingDiscordChannelStep new_messages
migrate_AtChat_LocalState_LoadingDiscordChannelStep migrate_messages old =
    case old of
        Evergreen.V74.AtChat.LocalState.LoadingDiscordChannelMessages ->
            Evergreen.V75.AtChat.LocalState.LoadingDiscordChannelMessages

        Evergreen.V74.AtChat.LocalState.LoadingDiscordChannelMessagesFailed w3_x0 ->
            Evergreen.V75.AtChat.LocalState.LoadingDiscordChannelMessagesFailed w3_x0

        Evergreen.V74.AtChat.LocalState.LoadingDiscordChannelAttachments w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.LocalState.LoadingDiscordChannelAttachments w3_x0 (migrate_messages w3_x1)


migrate_AtChat_Pages_Admin_TypeThatIsAlwaysInvalid :
    Evergreen.V74.AtChat.Pages.Admin.TypeThatIsAlwaysInvalid
    -> Evergreen.V75.AtChat.Pages.Admin.TypeThatIsAlwaysInvalid
migrate_AtChat_Pages_Admin_TypeThatIsAlwaysInvalid old =
    case old of
        Evergreen.V74.AtChat.Pages.Admin.TypeThatIsAlwaysInvalid ->
            Evergreen.V75.AtChat.Pages.Admin.TypeThatIsAlwaysInvalid


migrate_VectorEditor_Shape_MirrorLine :
    Evergreen.V74.VectorEditor.Shape.MirrorLine
    -> Evergreen.V75.VectorEditor.Shape.MirrorLine
migrate_VectorEditor_Shape_MirrorLine old =
    { point = old.point
    , degrees = old.degrees
    }


migrate_AtChat_WordSpellingGame_ActionWithTime :
    Evergreen.V65.AtChat.WordSpellingGame.ActionWithTime
    -> Evergreen.V75.AtChat.WordSpellingGame.ActionWithTime
migrate_AtChat_WordSpellingGame_ActionWithTime old =
    { userId = old.userId
    , time = old.time
    , change = migrate_AtChat_WordSpellingGame_Action old.change
    }


migrate_AtChat_WordSpellingGame_Shared :
    Evergreen.V65.AtChat.WordSpellingGame.Shared
    -> Evergreen.V75.AtChat.WordSpellingGame.Shared
migrate_AtChat_WordSpellingGame_Shared old =
    { board = SeqDict.map (\_ -> migrate_AtChat_WordSpellingGame_LetterOrWildcard) old.board
    , players = migrate_Nonempty_Nonempty migrate_AtChat_WordSpellingGame_Player old.players
    , turnCount = old.turnCount
    , passingStartedAt = old.passingStartedAt
    , lastPlacement = Maybe.map migrate_AtChat_WordSpellingGame_AnimatedPlacement old.lastPlacement
    , attemptsLeft = migrate_OneOrGreater_OneOrGreater old.attemptsLeft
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
    Evergreen.V65.AtChat.WordSpellingGame.ValidatedSetup
    -> Evergreen.V75.AtChat.WordSpellingGame.ValidatedSetup
migrate_AtChat_WordSpellingGame_ValidatedSetup old =
    { timeControls = old.timeControls
    , traySize = migrate_OneOrGreater_OneOrGreater old.traySize
    , fullTrayBonus = old.fullTrayBonus
    , createdBy = old.createdBy
    , seed = old.seed
    , letters =
        migrate_NonemptyDict_NonemptyDict
            migrate_AtChat_WordSpellingGame_LetterOrWildcard
            (\w3_r2 -> { count = migrate_OneOrGreater_OneOrGreater w3_r2.count, value = w3_r2.value })
            old.letters
    , language = migrate_AtChat_WordSpellingGame_Language old.language
    , placeWordAttempts = migrate_OneOrGreater_OneOrGreater old.placeWordAttempts
    }


migrate_AtChat_LocalState_AdminData_DiscordChannel :
    Evergreen.V74.AtChat.LocalState.AdminData_DiscordChannel
    -> Evergreen.V75.AtChat.LocalState.AdminData_DiscordChannel
migrate_AtChat_LocalState_AdminData_DiscordChannel old =
    { name = old.name
    , messageCount = old.messageCount
    , threadCount = old.threadCount
    , threadMessageCount = old.threadMessageCount
    , firstMessage = old.firstMessage
    , permissionOverwrites = old.permissionOverwrites
    }


migrate_AtChat_LocalState_AdminData_GuildChannel :
    Evergreen.V74.AtChat.LocalState.AdminData_GuildChannel
    -> Evergreen.V75.AtChat.LocalState.AdminData_GuildChannel
migrate_AtChat_LocalState_AdminData_GuildChannel old =
    { name = old.name
    , messageCount = old.messageCount
    }


migrate_AtChat_LocalState_CallStatus :
    Evergreen.V74.AtChat.LocalState.CallStatus
    -> Evergreen.V75.AtChat.LocalState.CallStatus
migrate_AtChat_LocalState_CallStatus old =
    case old of
        Evergreen.V74.AtChat.LocalState.NotInCall ->
            Evergreen.V75.AtChat.LocalState.NotInCall

        Evergreen.V74.AtChat.LocalState.ConnectedToCall w3_x0 ->
            Evergreen.V75.AtChat.LocalState.ConnectedToCall w3_x0


migrate_AtChat_LocalState_LastRequest :
    Evergreen.V74.AtChat.LocalState.LastRequest
    -> Evergreen.V75.AtChat.LocalState.LastRequest
migrate_AtChat_LocalState_LastRequest old =
    case old of
        Evergreen.V74.AtChat.LocalState.NoRequestsMade ->
            Evergreen.V75.AtChat.LocalState.NoRequestsMade

        Evergreen.V74.AtChat.LocalState.LastRequest w3_x0 ->
            Evergreen.V75.AtChat.LocalState.LastRequest w3_x0


migrate_AtChat_LocalState_DiscordGatewayStatus :
    Evergreen.V74.AtChat.LocalState.DiscordGatewayStatus
    -> Evergreen.V75.AtChat.LocalState.DiscordGatewayStatus
migrate_AtChat_LocalState_DiscordGatewayStatus old =
    { websocketIsOpen = old.websocketIsOpen
    , failedReconnectAttempts = old.failedReconnectAttempts
    }


migrate_AtChat_Pagination_PageStatus :
    (old_a -> new_a)
    -> Evergreen.V65.AtChat.Pagination.PageStatus old_a
    -> Evergreen.V65.AtChat.Pagination.PageStatus new_a
migrate_AtChat_Pagination_PageStatus migrate_a old =
    case old of
        Evergreen.V65.AtChat.Pagination.PageLoading ->
            Evergreen.V65.AtChat.Pagination.PageLoading

        Evergreen.V65.AtChat.Pagination.PageLoaded w3_x0 ->
            Evergreen.V65.AtChat.Pagination.PageLoaded (Array.map migrate_a w3_x0)


migrate_AtChat_User_BackendUserStatus :
    Evergreen.V65.AtChat.User.BackendUserStatus
    -> Evergreen.V75.AtChat.User.BackendUserStatus
migrate_AtChat_User_BackendUserStatus old =
    case old of
        Evergreen.V65.AtChat.User.DeletedUser ->
            Evergreen.V75.AtChat.User.DeletedUser

        Evergreen.V65.AtChat.User.UserHasEmail w3_x0 ->
            Evergreen.V75.AtChat.User.UserHasEmail w3_x0


migrate_AtChat_Game_BackendGameData :
    Evergreen.V65.AtChat.Game.BackendGameData
    -> Evergreen.V75.AtChat.Game.BackendGameData
migrate_AtChat_Game_BackendGameData old =
    case old of
        Evergreen.V65.AtChat.Game.GameData_Go w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.Game.GameData_Go w3_x0 w3_x1

        Evergreen.V65.AtChat.Game.GameData_WordSpellingGame w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Game.GameData_WordSpellingGame
                (migrate_AtChat_WordSpellingGame_ValidatedSetup w3_x0)
                (Array.map migrate_AtChat_WordSpellingGame_ActionWithTime w3_x1)
                (migrate_AtChat_WordSpellingGame_Shared w3_x2)

        Evergreen.V65.AtChat.Game.GameData_SheepGame w3_x0 w3_x1 w3_x2 ->
            Evergreen.V75.AtChat.Game.GameData_SheepGame w3_x0 w3_x1 w3_x2


migrate_AtChat_WordSpellingGame_Action :
    Evergreen.V65.AtChat.WordSpellingGame.Action
    -> Evergreen.V75.AtChat.WordSpellingGame.Action
migrate_AtChat_WordSpellingGame_Action old =
    case old of
        Evergreen.V65.AtChat.WordSpellingGame.PlaceWord w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.WordSpellingGame.PlaceWord
                (migrate_AtChat_WordSpellingGame_PlacedWord w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_WordSpellingGame_IsValid w3_x1)

        Evergreen.V65.AtChat.WordSpellingGame.ReplaceTrayOrPass ->
            Evergreen.V75.AtChat.WordSpellingGame.ReplaceTrayOrPass

        Evergreen.V65.AtChat.WordSpellingGame.JoinGame ->
            Evergreen.V75.AtChat.WordSpellingGame.JoinGame

        Evergreen.V65.AtChat.WordSpellingGame.Premove w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.WordSpellingGame.Premove
                (migrate_AtChat_WordSpellingGame_PlacedWord w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_WordSpellingGame_IsValid w3_x1)

        Evergreen.V65.AtChat.WordSpellingGame.CancelPremove ->
            Evergreen.V75.AtChat.WordSpellingGame.CancelPremove

        Evergreen.V65.AtChat.WordSpellingGame.AddedReaction w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.WordSpellingGame.AddedReaction
                (migrate_AtChat_WordSpellingGame_ReactionTarget w3_x0)
                w3_x1

        Evergreen.V65.AtChat.WordSpellingGame.RemovedReaction w3_x0 w3_x1 ->
            Evergreen.V75.AtChat.WordSpellingGame.RemovedReaction
                (migrate_AtChat_WordSpellingGame_ReactionTarget w3_x0)
                w3_x1


migrate_AtChat_WordSpellingGame_AnimatedPlacement :
    Evergreen.V65.AtChat.WordSpellingGame.AnimatedPlacement
    -> Evergreen.V75.AtChat.WordSpellingGame.AnimatedPlacement
migrate_AtChat_WordSpellingGame_AnimatedPlacement old =
    { startTime = old.startTime
    , cells =
        List.map
            (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_AtChat_WordSpellingGame_LetterOrWildcard w3_t2_1 ))
            old.cells
    , isValid = migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_WordSpellingGame_IsValid old.isValid
    }


migrate_AtChat_WordSpellingGame_LetterOrWildcard :
    Evergreen.V65.AtChat.WordSpellingGame.LetterOrWildcard
    -> Evergreen.V75.AtChat.WordSpellingGame.LetterOrWildcard
migrate_AtChat_WordSpellingGame_LetterOrWildcard old =
    case old of
        Evergreen.V65.AtChat.WordSpellingGame.Letter w3_x0 ->
            Evergreen.V75.AtChat.WordSpellingGame.Letter (migrate_AtChat_WordSpellingGame_Letter w3_x0)

        Evergreen.V65.AtChat.WordSpellingGame.Wildcard ->
            Evergreen.V75.AtChat.WordSpellingGame.Wildcard


migrate_AtChat_WordSpellingGame_Player :
    Evergreen.V65.AtChat.WordSpellingGame.Player
    -> Evergreen.V75.AtChat.WordSpellingGame.Player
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
    Evergreen.V65.AtChat.WordSpellingGame.ReactionTarget
    -> Evergreen.V75.AtChat.WordSpellingGame.ReactionTarget
migrate_AtChat_WordSpellingGame_ReactionTarget old =
    case old of
        Evergreen.V65.AtChat.WordSpellingGame.MoveReaction w3_x0 ->
            Evergreen.V75.AtChat.WordSpellingGame.MoveReaction w3_x0


migrate_AtChat_WordSpellingGame_Reactions :
    Evergreen.V65.AtChat.WordSpellingGame.Reactions
    -> Evergreen.V75.AtChat.WordSpellingGame.Reactions
migrate_AtChat_WordSpellingGame_Reactions old =
    old


migrate_Nonempty_Nonempty :
    (old_a -> new_a)
    -> Evergreen.V59.Nonempty.Nonempty old_a
    -> Evergreen.V59.Nonempty.Nonempty new_a
migrate_Nonempty_Nonempty migrate_a old =
    case old of
        Evergreen.V59.Nonempty.Nonempty w3_x0 w3_x1 ->
            Evergreen.V59.Nonempty.Nonempty (migrate_a w3_x0) (List.map migrate_a w3_x1)


migrate_AtChat_WordSpellingGame_Language :
    Evergreen.V65.AtChat.WordSpellingGame.Language
    -> Evergreen.V75.AtChat.WordSpellingGame.Language
migrate_AtChat_WordSpellingGame_Language old =
    case old of
        Evergreen.V65.AtChat.WordSpellingGame.English ->
            Evergreen.V75.AtChat.WordSpellingGame.English

        Evergreen.V65.AtChat.WordSpellingGame.Swedish ->
            Evergreen.V75.AtChat.WordSpellingGame.Swedish


migrate_AtChat_WordSpellingGame_IsValid :
    Evergreen.V65.AtChat.WordSpellingGame.IsValid
    -> Evergreen.V75.AtChat.WordSpellingGame.IsValid
migrate_AtChat_WordSpellingGame_IsValid old =
    case old of
        Evergreen.V65.AtChat.WordSpellingGame.IsValid w3_x0 ->
            Evergreen.V75.AtChat.WordSpellingGame.IsValid w3_x0

        Evergreen.V65.AtChat.WordSpellingGame.IsNotValid ->
            Evergreen.V75.AtChat.WordSpellingGame.IsNotValid


migrate_AtChat_WordSpellingGame_PlacedWord :
    Evergreen.V65.AtChat.WordSpellingGame.PlacedWord
    -> Evergreen.V75.AtChat.WordSpellingGame.PlacedWord
migrate_AtChat_WordSpellingGame_PlacedWord old =
    { start = old.start
    , isVertical = old.isVertical
    , letters = migrate_Nonempty_Nonempty migrate_AtChat_WordSpellingGame_LetterOrWildcard old.letters
    }


migrate_AtChat_WordSpellingGame_Letter :
    Evergreen.V65.AtChat.WordSpellingGame.Letter
    -> Evergreen.V75.AtChat.WordSpellingGame.Letter
migrate_AtChat_WordSpellingGame_Letter old =
    case old of
        Evergreen.V65.AtChat.WordSpellingGame.LetterChar w3_x0 ->
            Evergreen.V75.AtChat.WordSpellingGame.LetterChar w3_x0


migrate_AtChat_IdArray_IdArray :
    (old_v -> new_v)
    -> Evergreen.V59.AtChat.IdArray.IdArray old_k old_v
    -> Evergreen.V59.AtChat.IdArray.IdArray new_k new_v
migrate_AtChat_IdArray_IdArray migrate_v old =
    case old of
        Evergreen.V59.AtChat.IdArray.IdArray w3_x0 ->
            Evergreen.V59.AtChat.IdArray.IdArray (Array.map migrate_v w3_x0)


migrate_AtChat_WordSpellingGame_PlacementResult :
    Evergreen.V65.AtChat.WordSpellingGame.PlacementResult
    -> Evergreen.V75.AtChat.WordSpellingGame.PlacementResult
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
