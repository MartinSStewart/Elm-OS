module Evergreen.Migrate.V74 exposing (model)

{-| How a Model saved by version 73 becomes one of version 74 (changed: Music.Model, Music.Screen, Music.Types.UiId, Paint.Model, Paint.Types.UiId, VectorEditor.Layer, VectorEditor.Model, VectorEditor.NodeId, VectorEditor.Types.UiId; new: VectorEditor.Shape.Layer, VectorEditor.Shape.MirrorLine, VectorEditor.Shape.Modifier, VectorEditor.Shape.ModifierKind, VectorEditor.Shape.Node, VectorEditor.Shape.NodeId, VectorEditor.Types.ModifierIndex; gone: VectorEditor.Node).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. Where there's a guess
after it, check that, and delete the word and its comment. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V74.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 74 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V59.Aac, Evergreen.V64.About.Types, Evergreen.V71.ActiveTime, Evergreen.V60.AppList, Evergreen.V69.AsciiCollab, Evergreen.V69.AsciiCollab.LocalGrid, Evergreen.V69.AsciiCollab.Types, Evergreen.V71.AtChat, Evergreen.V59.AtChat.BackendMsgLog, Evergreen.V65.AtChat.Call, Evergreen.V59.AtChat.ChannelDescription, Evergreen.V59.AtChat.ChannelName, Evergreen.V59.AtChat.CssPixels, Evergreen.V64.AtChat.CustomEmoji, Evergreen.V59.AtChat.Discord, Evergreen.V59.AtChat.DiscordUserData, Evergreen.V65.AtChat.DmChannel, Evergreen.V65.AtChat.DmChannelId, Evergreen.V65.AtChat.Drawing, Evergreen.V59.AtChat.Effect.Http, Evergreen.V59.AtChat.Effect.Lamdera, Evergreen.V59.AtChat.Effect.Time, Evergreen.V59.AtChat.Effect.Websocket, Evergreen.V59.AtChat.EmailAddress, Evergreen.V64.AtChat.Embed, Evergreen.V65.AtChat.Emoji, Evergreen.V59.AtChat.Encryption, Evergreen.V59.AtChat.FileName, Evergreen.V64.AtChat.FileStatus, Evergreen.V65.AtChat.Game, Evergreen.V65.AtChat.Go, Evergreen.V59.AtChat.GuildName, Evergreen.V65.AtChat.Id, Evergreen.V59.AtChat.IdArray, Evergreen.V65.AtChat.LinkedAndOtherDiscordUsers, Evergreen.V59.AtChat.Local, Evergreen.V65.AtChat.LocalState, Evergreen.V65.AtChat.Log, Evergreen.V59.AtChat.MembersAndOwner, Evergreen.V65.AtChat.Message, Evergreen.V65.AtChat.MessageArray, Evergreen.V65.AtChat.MuteSettings, Evergreen.V65.AtChat.Pages.Admin, Evergreen.V65.AtChat.Pagination, Evergreen.V65.AtChat.PeerToPeer, Evergreen.V59.AtChat.PersonName, Evergreen.V59.AtChat.Ports, Evergreen.V59.AtChat.Postmark, Evergreen.V65.AtChat.Protocol, Evergreen.V59.AtChat.Range, Evergreen.V65.AtChat.RichText, Evergreen.V59.AtChat.SafeFloat, Evergreen.V59.AtChat.SecretId, Evergreen.V59.AtChat.SessionIdHash, Evergreen.V65.AtChat.SetViewing, Evergreen.V65.AtChat.SheepGame, Evergreen.V59.AtChat.Slack, Evergreen.V64.AtChat.Sticker, Evergreen.V65.AtChat.TextEditor, Evergreen.V65.AtChat.Thread, Evergreen.V59.AtChat.TimeInMinutes, Evergreen.V65.AtChat.ToBackendLog, Evergreen.V69.AtChat.Types, Evergreen.V59.AtChat.UInt64, Evergreen.V59.AtChat.Url, Evergreen.V65.AtChat.User, Evergreen.V59.AtChat.UserAgent, Evergreen.V59.AtChat.UserColor, Evergreen.V65.AtChat.UserSession, Evergreen.V65.AtChat.VisibleMessages, Evergreen.V65.AtChat.WordSpellingGame, Evergreen.V59.AtChat.X25519, Evergreen.V63.Atlas, Evergreen.V70.Audio, Evergreen.V63.Audio.SourceId, Evergreen.V70.AudioFile, Evergreen.V70.AuditLog, Evergreen.V71.Blogs, Evergreen.V63.Blogs.PostId, Evergreen.V69.Blogs.Types, Evergreen.V71.Bluesky, Evergreen.V63.Bluesky.Api, Evergreen.V63.Bluesky.Did, Evergreen.V63.Bluesky.PostUri, Evergreen.V69.Bluesky.Types, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V69.Calculator, Evergreen.V69.Calculator.Types, Evergreen.V63.Calendar, Evergreen.V61.Calendar.ICal, Evergreen.V63.Calendar.LinkId, Evergreen.V69.Calendar.Types, Evergreen.V61.Calendar.Zone, Evergreen.V64.Chess, Evergreen.V63.Chess.Api, Evergreen.V64.Chess.Board, Evergreen.V59.Chess.Bot, Evergreen.V63.Chess.Computer, Evergreen.V63.Chess.GameId, Evergreen.V63.Chess.History, Evergreen.V59.Chess.Rules, Evergreen.V59.Chess.Sounds, Evergreen.V59.Chess.Stream, Evergreen.V69.Chess.Types, Evergreen.V63.Chess.UserId, Evergreen.V73.Code, Evergreen.V34.Code.Annotate, Evergreen.V60.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V60.Code.Module, Evergreen.V63.Code.StashId, Evergreen.V73.Code.Suggest, Evergreen.V73.Code.Types, Evergreen.V60.Code.Undo, Evergreen.V66.CodeEditor, Evergreen.V60.CodeEditor.Declarations, Evergreen.V66.CodeEditor.Document, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V60.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V60.Compiler.Parse.Declaration, Evergreen.V60.Compiler.Parse.Module, Evergreen.V64.Coord, Evergreen.V29.Data.Map, Evergreen.V64.Display, Evergreen.V71.Doom, Evergreen.V71.Doom.Machine, Evergreen.V70.Doom.Screen, Evergreen.V70.Doom.Sounds, Evergreen.V71.Doom.Types, Evergreen.V70.Doom.Wads, Evergreen.V53.Drawing, Evergreen.V69.Editor, Evergreen.V69.Editor.Types, Evergreen.V63.Effect, Evergreen.V70.ElmDoom.Angle, Evergreen.V70.ElmDoom.Audio.Music, Evergreen.V70.ElmDoom.Audio.Sound, Evergreen.V71.ElmDoom.Automap, Evergreen.V70.ElmDoom.Config, Evergreen.V70.ElmDoom.Data, Evergreen.V70.ElmDoom.Defs, Evergreen.V70.ElmDoom.Demo, Evergreen.V71.ElmDoom.Engine, Evergreen.V70.ElmDoom.Event, Evergreen.V70.ElmDoom.Finale, Evergreen.V70.ElmDoom.Fixed, Evergreen.V70.ElmDoom.Game, Evergreen.V70.ElmDoom.Gfx, Evergreen.V70.ElmDoom.Hud.Messages, Evergreen.V70.ElmDoom.Hud.StatusBar, Evergreen.V70.ElmDoom.Info.MobjType, Evergreen.V70.ElmDoom.Info.Sfx, Evergreen.V70.ElmDoom.Info.Sprite, Evergreen.V70.ElmDoom.Info.State, Evergreen.V70.ElmDoom.Input, Evergreen.V70.ElmDoom.Intermission, Evergreen.V70.ElmDoom.Level, Evergreen.V70.ElmDoom.Menu, Evergreen.V70.ElmDoom.Mobj, Evergreen.V70.ElmDoom.Play.Env, Evergreen.V70.ElmDoom.Play.Setup, Evergreen.V70.ElmDoom.Player, Evergreen.V70.ElmDoom.Random, Evergreen.V71.ElmDoom.Render.Data, Evergreen.V71.ElmDoom.Render.Internal, Evergreen.V70.ElmDoom.Render.Mem, Evergreen.V71.ElmDoom.Shell, Evergreen.V70.ElmDoom.Sound, Evergreen.V70.ElmDoom.Thinker, Evergreen.V70.ElmDoom.Ticcmd, Evergreen.V70.ElmDoom.Video, Evergreen.V70.ElmDoom.Video.Internal, Evergreen.V70.ElmDoom.Wad, Evergreen.V70.ElmDoom.Wipe, Evergreen.V70.ElmDoom.World, Evergreen.V66.ElmSyntax, Evergreen.V69.Elmboy, Evergreen.V69.Email, Evergreen.V63.Email.Imap, Evergreen.V69.Email.Types, Evergreen.V63.Email.Uid, Evergreen.V56.Emoji, Evergreen.V64.FilePicker.Types, Evergreen.V71.GameBoy, Evergreen.V57.GameBoy.Catalogue, Evergreen.V69.GameBoy.Types, Evergreen.V59.Generated.PackageSources, Evergreen.V63.Git.CommitHash, Evergreen.V69.Git.Types, Evergreen.V73.GithubApiKey, Evergreen.V70.GoGame, Evergreen.V68.GoGame.Bot, Evergreen.V68.GoGame.Rules, Evergreen.V69.GoGame.Types, Evergreen.V69.HackerNews, Evergreen.V69.HackerNews.Types, Evergreen.V46.HostMessage, Evergreen.V64.Image, Evergreen.V65.ImageCache, Evergreen.V68.Inspect, Evergreen.V69.Install, Evergreen.V69.Install.Types, Evergreen.V68.Interpreter.Machine, Evergreen.V68.Interpreter.Program, Evergreen.V73.Interpreter.Shims, Evergreen.V60.Interpreter.Syntax, Evergreen.V68.Interpreter.Types, Evergreen.V57.Layout, Evergreen.V64.LiveVideo, Evergreen.V71.MediaViewer, Evergreen.V69.MediaViewer.Types, Evergreen.V70.MediaViewer.Videos, Evergreen.V65.Microphone, Evergreen.V72.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V72.MidiViewer.Types, Evergreen.V57.ModelViewer, Evergreen.V69.ModelViewer.Types, Evergreen.V56.Mp3, Evergreen.V61.Mp4, Evergreen.V68.MsgHistory, Evergreen.V56.Music.Archive, Evergreen.V63.Music.SongId, Evergreen.V69.Network, Evergreen.V29.Network.Ipv4, Evergreen.V69.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V69.News.Types, Evergreen.V59.Nonempty, Evergreen.V52.NonemptyArray, Evergreen.V59.NonemptyDict, Evergreen.V59.NonemptySet, Evergreen.V59.NonemptyString, Evergreen.V58.Notifications, Evergreen.V59.OneOrGreater, Evergreen.V62.Opus, Evergreen.V64.Opus.Encoder, Evergreen.V71.Paint.ColorSpace, Evergreen.V56.PictureInfo, Evergreen.V71.Reddit, Evergreen.V69.Reddit.Api, Evergreen.V63.Reddit.CommentId, Evergreen.V69.Reddit.Messages, Evergreen.V63.Reddit.PostId, Evergreen.V70.Reddit.Types, Evergreen.V70.Replay.Types, Evergreen.V66.Rules.AllConstructors, Evergreen.V60.Rules.Ast, Evergreen.V66.Rules.Config, Evergreen.V62.Rules.Halts, Evergreen.V62.Rules.Halts.SizeChange, Evergreen.V66.Rules.Local, Evergreen.V66.Rules.ModuleHeaders, Evergreen.V60.Rules.OnlyOwnUiIds, Evergreen.V66.Rules.Project, Evergreen.V60.Rules.QualifiedImports, Evergreen.V66.Rules.Run, Evergreen.V66.Rules.UnusedCode, Evergreen.V66.Rules.UnusedExports, Evergreen.V71.SavedPictures, Evergreen.V57.SoundVolume, Evergreen.V58.SourceCode, Evergreen.V56.Spreadsheet, Evergreen.V69.Spreadsheet.Types, Evergreen.V66.Sprite, Evergreen.V58.Sprites, Evergreen.V56.StartupSound, Evergreen.V70.Streamed, Evergreen.V68.Syncthing, Evergreen.V63.Syncthing.DeviceId, Evergreen.V63.Syncthing.FolderId, Evergreen.V56.Syncthing.Protobuf, Evergreen.V67.Syncthing.Protocol, Evergreen.V72.Syncthing.Types, Evergreen.V73.SystemInfo, Evergreen.V73.SystemInfo.Types, Evergreen.V70.TextCursor, Evergreen.V66.TextInput, Evergreen.V67.TextInputMultiline, Evergreen.V57.TicTacToe, Evergreen.V69.TicTacToe.Types, Evergreen.V66.TypeCheck, Evergreen.V60.TypeCheck.Changes, Evergreen.V66.TypeCheck.Run, Evergreen.V66.TypeCheck.Saved, Evergreen.V71.Ui, Evergreen.V54.Units, Evergreen.V49.VectorEditor.Fill, Evergreen.V70.VideoFile, Evergreen.V64.VideoFile.FileId, Evergreen.V64.VideoStream, Evergreen.V61.Vorbis, Evergreen.V63.Weather, Evergreen.V69.Weather.Types, Evergreen.V71.WebViewer, Evergreen.V71.WebViewer.Picture, Evergreen.V69.WebViewer.Types, Evergreen.V71.Wikipedia, Evergreen.V56.Wikipedia.Api, Evergreen.V69.Wikipedia.Types, Evergreen.V72.Workers, Evergreen.V71.WorldMap, Evergreen.V59.WorldMap.Api, Evergreen.V69.WorldMap.Types, Evergreen.V61.Xm, Evergreen.V73.YouTube, Evergreen.V73.YouTube.Api, Evergreen.V63.YouTube.Bilibili, Evergreen.V73.YouTube.Player, Evergreen.V62.YouTube.Subtitles, Evergreen.V73.YouTube.Types, Evergreen.V73.YouTube.Vimeo.
A function of version 74 can still be called as `Evergreen.V74.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Dict
import Evergreen.V59.AtChat.Discord
import Evergreen.V59.AtChat.Encryption
import Evergreen.V59.AtChat.IdArray
import Evergreen.V59.AtChat.Local
import Evergreen.V59.AtChat.MembersAndOwner
import Evergreen.V59.AtChat.SecretId
import Evergreen.V59.AtChat.Slack
import Evergreen.V59.Nonempty
import Evergreen.V59.NonemptyDict
import Evergreen.V59.NonemptySet
import Evergreen.V64.Coord
import Evergreen.V64.Display
import Evergreen.V64.VectorEditor
import Evergreen.V65.AtChat.Drawing
import Evergreen.V65.AtChat.Id
import Evergreen.V65.AtChat.LocalState
import Evergreen.V65.AtChat.Message
import Evergreen.V65.AtChat.MessageArray
import Evergreen.V65.AtChat.Pages.Admin
import Evergreen.V65.AtChat.Pagination
import Evergreen.V65.AtChat.Protocol
import Evergreen.V65.AtChat.RichText
import Evergreen.V65.AtChat.Thread
import Evergreen.V65.AtChat.UserSession
import Evergreen.V65.AtChat.VisibleMessages
import Evergreen.V69.AtChat.Types
import Evergreen.V69.Music.Types
import Evergreen.V69.VectorEditor.Types
import Evergreen.V70.Music
import Evergreen.V70.TextCursor
import Evergreen.V71.ActiveTime
import Evergreen.V71.AtChat
import Evergreen.V71.Paint
import Evergreen.V71.Paint.Types
import Evergreen.V71.Ui
import Evergreen.V72.Replay
import Evergreen.V72.Replay.Stepper
import Evergreen.V73.FilePicker
import Evergreen.V73.Main
import Evergreen.V73.PictureZoom
import Evergreen.V73.SystemInfo
import Evergreen.V73.SystemInfo.Types
import Evergreen.V73.UiId
import Evergreen.V74.AtChat
import Evergreen.V74.AtChat.LocalState
import Evergreen.V74.AtChat.Pages.Admin
import Evergreen.V74.AtChat.Protocol
import Evergreen.V74.AtChat.Types
import Evergreen.V74.Display
import Evergreen.V74.FilePicker
import Evergreen.V74.Main
import Evergreen.V74.Paint
import Evergreen.V74.Paint.Types
import Evergreen.V74.PictureZoom
import Evergreen.V74.Replay
import Evergreen.V74.Replay.Stepper
import Evergreen.V74.SystemInfo
import Evergreen.V74.SystemInfo.Types
import Evergreen.V74.UiId
import Evergreen.V74.VectorEditor
import Evergreen.V74.VectorEditor.Shape
import Evergreen.V74.VectorEditor.Types
import Quantity
import SeqDict
import SeqSet


model : Evergreen.V73.Main.Model -> Evergreen.V74.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V73.Main.Model -> Evergreen.V74.Main.Model
migrate_Main_Model old =
    { displays = List.map migrate_Display_Display old.displays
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
    , screenCapture = Nothing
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
    , music = migrate_Music_Model old.music
    , spreadsheet = old.spreadsheet
    , syncthing = old.syncthing
    , atChat = migrate_AtChat_Model old.atChat
    , replay = migrate_Replay_Model old.replay
    , msgHistory = old.msgHistory
    , auditLog = old.auditLog
    , calendar = old.calendar
    , youTube = old.youTube
    , goGame = old.goGame
    , doom = old.doom
    , pointerCaptured = old.pointerCaptured
    , displaySettings = Evergreen.V74.Display.noSettings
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


migrate_FilePicker_Model : Evergreen.V73.FilePicker.Model -> Evergreen.V74.FilePicker.Model
migrate_FilePicker_Model old =
    Maybe.map (\w3_r2 -> { for = migrate_UiId_App w3_r2.for, tab = w3_r2.tab }) old


migrate_Main_PowerAction : Evergreen.V73.Main.PowerAction -> Evergreen.V74.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V73.Main.PowerOff ->
            Evergreen.V74.Main.PowerOff

        Evergreen.V73.Main.Restart ->
            Evergreen.V74.Main.Restart


migrate_Music_Model : Evergreen.V70.Music.Model -> Evergreen.V70.Music.Model
migrate_Music_Model old =
    Evergreen.V70.Music.init


migrate_Paint_Model : Evergreen.V71.Paint.Model -> Evergreen.V74.Paint.Model
migrate_Paint_Model old =
    { canvas = migrate_Paint_Canvas old.canvas
    , color = old.color
    , space = migrate_Paint_Types_Space old.space
    , channels = old.channels
    , pickingColor = old.pickingColor
    , brush = old.brush
    , tool = migrate_Paint_Types_Tool old.tool
    , dithering = False
    , ditherLevel = Evergreen.V74.Paint.init.ditherLevel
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


migrate_PictureZoom_Model : Evergreen.V73.PictureZoom.Model -> Evergreen.V74.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_Replay_Model : Evergreen.V72.Replay.Model -> Evergreen.V74.Replay.Model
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


migrate_UiId_App : Evergreen.V73.UiId.App -> Evergreen.V74.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V73.UiId.AboutApp ->
            Evergreen.V74.UiId.AboutApp

        Evergreen.V73.UiId.NewsApp ->
            Evergreen.V74.UiId.NewsApp

        Evergreen.V73.UiId.HackerNewsApp ->
            Evergreen.V74.UiId.HackerNewsApp

        Evergreen.V73.UiId.EmailApp ->
            Evergreen.V74.UiId.EmailApp

        Evergreen.V73.UiId.WebViewerApp ->
            Evergreen.V74.UiId.WebViewerApp

        Evergreen.V73.UiId.AsciiCollabApp ->
            Evergreen.V74.UiId.AsciiCollabApp

        Evergreen.V73.UiId.CalculatorApp ->
            Evergreen.V74.UiId.CalculatorApp

        Evergreen.V73.UiId.TicTacToeApp ->
            Evergreen.V74.UiId.TicTacToeApp

        Evergreen.V73.UiId.PaintApp ->
            Evergreen.V74.UiId.PaintApp

        Evergreen.V73.UiId.VectorEditorApp ->
            Evergreen.V74.UiId.VectorEditorApp

        Evergreen.V73.UiId.EditorApp ->
            Evergreen.V74.UiId.EditorApp

        Evergreen.V73.UiId.CodeApp ->
            Evergreen.V74.UiId.CodeApp

        Evergreen.V73.UiId.MediaViewerApp ->
            Evergreen.V74.UiId.MediaViewerApp

        Evergreen.V73.UiId.InstallApp ->
            Evergreen.V74.UiId.InstallApp

        Evergreen.V73.UiId.GitApp ->
            Evergreen.V74.UiId.GitApp

        Evergreen.V73.UiId.ModelViewerApp ->
            Evergreen.V74.UiId.ModelViewerApp

        Evergreen.V73.UiId.MidiViewerApp ->
            Evergreen.V74.UiId.MidiViewerApp

        Evergreen.V73.UiId.SystemInfoApp ->
            Evergreen.V74.UiId.SystemInfoApp

        Evergreen.V73.UiId.NetworkApp ->
            Evergreen.V74.UiId.NetworkApp

        Evergreen.V73.UiId.WeatherApp ->
            Evergreen.V74.UiId.WeatherApp

        Evergreen.V73.UiId.ChessApp ->
            Evergreen.V74.UiId.ChessApp

        Evergreen.V73.UiId.BlueskyApp ->
            Evergreen.V74.UiId.BlueskyApp

        Evergreen.V73.UiId.BlogsApp ->
            Evergreen.V74.UiId.BlogsApp

        Evergreen.V73.UiId.RedditApp ->
            Evergreen.V74.UiId.RedditApp

        Evergreen.V73.UiId.GameBoyApp ->
            Evergreen.V74.UiId.GameBoyApp

        Evergreen.V73.UiId.WorldMapApp ->
            Evergreen.V74.UiId.WorldMapApp

        Evergreen.V73.UiId.WikipediaApp ->
            Evergreen.V74.UiId.WikipediaApp

        Evergreen.V73.UiId.MusicApp ->
            Evergreen.V74.UiId.MusicApp

        Evergreen.V73.UiId.SpreadsheetApp ->
            Evergreen.V74.UiId.SpreadsheetApp

        Evergreen.V73.UiId.SyncthingApp ->
            Evergreen.V74.UiId.SyncthingApp

        Evergreen.V73.UiId.AtChatApp ->
            Evergreen.V74.UiId.AtChatApp

        Evergreen.V73.UiId.CalendarApp ->
            Evergreen.V74.UiId.CalendarApp

        Evergreen.V73.UiId.YouTubeApp ->
            Evergreen.V74.UiId.YouTubeApp

        Evergreen.V73.UiId.GoGameApp ->
            Evergreen.V74.UiId.GoGameApp

        Evergreen.V73.UiId.DoomApp ->
            Evergreen.V74.UiId.DoomApp


migrate_UiId_UiId : Evergreen.V73.UiId.UiId -> Evergreen.V74.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V73.UiId.SystemInfo w3_x0 ->
            Evergreen.V74.UiId.SystemInfo (migrate_SystemInfo_Types_UiId w3_x0)

        Evergreen.V73.UiId.Editor w3_x0 ->
            Evergreen.V74.UiId.Editor w3_x0

        Evergreen.V73.UiId.Weather w3_x0 ->
            Evergreen.V74.UiId.Weather w3_x0

        Evergreen.V73.UiId.PowerOffButton ->
            Evergreen.V74.UiId.PowerOffButton

        Evergreen.V73.UiId.RestartButton ->
            Evergreen.V74.UiId.RestartButton

        Evergreen.V73.UiId.ConfirmPowerButton ->
            Evergreen.V74.UiId.ConfirmPowerButton

        Evergreen.V73.UiId.CancelPowerButton ->
            Evergreen.V74.UiId.CancelPowerButton

        Evergreen.V73.UiId.RetryJobButton w3_x0 ->
            Evergreen.V74.UiId.RetryJobButton w3_x0

        Evergreen.V73.UiId.StopJobButton w3_x0 ->
            Evergreen.V74.UiId.StopJobButton w3_x0

        Evergreen.V73.UiId.NotificationButton w3_x0 ->
            Evergreen.V74.UiId.NotificationButton w3_x0

        Evergreen.V73.UiId.BrightnessDownButton ->
            Evergreen.V74.UiId.BrightnessDownButton

        Evergreen.V73.UiId.BrightnessUpButton ->
            Evergreen.V74.UiId.BrightnessUpButton

        Evergreen.V73.UiId.VolumeDownButton ->
            Evergreen.V74.UiId.VolumeDownButton

        Evergreen.V73.UiId.VolumeUpButton ->
            Evergreen.V74.UiId.VolumeUpButton

        Evergreen.V73.UiId.MuteButton ->
            Evergreen.V74.UiId.MuteButton

        Evergreen.V73.UiId.TestSoundButton ->
            Evergreen.V74.UiId.TestSoundButton

        Evergreen.V73.UiId.OlderSoundDriverButton ->
            Evergreen.V74.UiId.OlderSoundDriverButton

        Evergreen.V73.UiId.Network w3_x0 ->
            Evergreen.V74.UiId.Network w3_x0

        Evergreen.V73.UiId.Calculator w3_x0 ->
            Evergreen.V74.UiId.Calculator w3_x0

        Evergreen.V73.UiId.TicTacToe w3_x0 ->
            Evergreen.V74.UiId.TicTacToe w3_x0

        Evergreen.V73.UiId.Paint w3_x0 ->
            Evergreen.V74.UiId.Paint (migrate_Paint_Types_UiId w3_x0)

        Evergreen.V73.UiId.Code w3_x0 ->
            Evergreen.V74.UiId.Code w3_x0

        Evergreen.V73.UiId.News w3_x0 ->
            Evergreen.V74.UiId.News w3_x0

        Evergreen.V73.UiId.HackerNews w3_x0 ->
            Evergreen.V74.UiId.HackerNews w3_x0

        Evergreen.V73.UiId.AsciiCollab w3_x0 ->
            Evergreen.V74.UiId.AsciiCollab w3_x0

        Evergreen.V73.UiId.Email w3_x0 ->
            Evergreen.V74.UiId.Email w3_x0

        Evergreen.V73.UiId.WebViewer w3_x0 ->
            Evergreen.V74.UiId.WebViewer w3_x0

        Evergreen.V73.UiId.MediaViewer w3_x0 ->
            Evergreen.V74.UiId.MediaViewer w3_x0

        Evergreen.V73.UiId.Install w3_x0 ->
            Evergreen.V74.UiId.Install w3_x0

        Evergreen.V73.UiId.Git w3_x0 ->
            Evergreen.V74.UiId.Git w3_x0

        Evergreen.V73.UiId.ModelViewer w3_x0 ->
            Evergreen.V74.UiId.ModelViewer w3_x0

        Evergreen.V73.UiId.MidiViewer w3_x0 ->
            Evergreen.V74.UiId.MidiViewer w3_x0

        Evergreen.V73.UiId.VectorEditor w3_x0 ->
            Evergreen.V74.UiId.VectorEditor (migrate_VectorEditor_Types_UiId w3_x0)

        Evergreen.V73.UiId.Chess w3_x0 ->
            Evergreen.V74.UiId.Chess w3_x0

        Evergreen.V73.UiId.Bluesky w3_x0 ->
            Evergreen.V74.UiId.Bluesky w3_x0

        Evergreen.V73.UiId.Blogs w3_x0 ->
            Evergreen.V74.UiId.Blogs w3_x0

        Evergreen.V73.UiId.Reddit w3_x0 ->
            Evergreen.V74.UiId.Reddit w3_x0

        Evergreen.V73.UiId.GameBoy w3_x0 ->
            Evergreen.V74.UiId.GameBoy w3_x0

        Evergreen.V73.UiId.WorldMap w3_x0 ->
            Evergreen.V74.UiId.WorldMap w3_x0

        Evergreen.V73.UiId.Wikipedia w3_x0 ->
            Evergreen.V74.UiId.Wikipedia w3_x0

        Evergreen.V73.UiId.Music w3_x0 ->
            Evergreen.V74.UiId.Music (migrate_Music_Types_UiId w3_x0)

        Evergreen.V73.UiId.Spreadsheet w3_x0 ->
            Evergreen.V74.UiId.Spreadsheet w3_x0

        Evergreen.V73.UiId.Syncthing w3_x0 ->
            Evergreen.V74.UiId.Syncthing w3_x0

        Evergreen.V73.UiId.AtChat w3_x0 ->
            Evergreen.V74.UiId.AtChat (migrate_AtChat_Types_UiId w3_x0)

        Evergreen.V73.UiId.Replay w3_x0 ->
            Evergreen.V74.UiId.Replay w3_x0

        Evergreen.V73.UiId.Calendar w3_x0 ->
            Evergreen.V74.UiId.Calendar w3_x0

        Evergreen.V73.UiId.SaveablePicture w3_x0 ->
            Evergreen.V74.UiId.SaveablePicture w3_x0

        Evergreen.V73.UiId.SavePictureButton w3_x0 ->
            Evergreen.V74.UiId.SavePictureButton w3_x0

        Evergreen.V73.UiId.PictureZoomOverlay ->
            Evergreen.V74.UiId.PictureZoomOverlay

        Evergreen.V73.UiId.FilePicker w3_x0 ->
            Evergreen.V74.UiId.FilePicker w3_x0

        Evergreen.V73.UiId.YouTube w3_x0 ->
            Evergreen.V74.UiId.YouTube w3_x0

        Evergreen.V73.UiId.GoGame w3_x0 ->
            Evergreen.V74.UiId.GoGame w3_x0

        Evergreen.V73.UiId.Doom w3_x0 ->
            Evergreen.V74.UiId.Doom w3_x0

        Evergreen.V73.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V74.UiId.UiSourceMapLine w3_x0

        Evergreen.V73.UiId.Lazy w3_x0 ->
            Evergreen.V74.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V73.UiId.AppFrame w3_x0 ->
            Evergreen.V74.UiId.AppFrame (migrate_UiId_App w3_x0)

        Evergreen.V73.UiId.AppListOverlay ->
            Evergreen.V74.UiId.AppListOverlay

        Evergreen.V73.UiId.AppListStart w3_x0 ->
            Evergreen.V74.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V73.UiId.AppListPanel ->
            Evergreen.V74.UiId.AppListPanel

        Evergreen.V73.UiId.WindowCloseButton w3_x0 ->
            Evergreen.V74.UiId.WindowCloseButton (migrate_UiId_App w3_x0)

        Evergreen.V73.UiId.WindowMuteButton w3_x0 ->
            Evergreen.V74.UiId.WindowMuteButton (migrate_UiId_App w3_x0)

        Evergreen.V73.UiId.WindowVolumeSlider w3_x0 ->
            Evergreen.V74.UiId.WindowVolumeSlider (migrate_UiId_App w3_x0)

        Evergreen.V73.UiId.AppListChooseKey ->
            Evergreen.V74.UiId.AppListText

        Evergreen.V73.UiId.AppListText ->
            Evergreen.V74.UiId.AppListText


migrate_VectorEditor_Model : Evergreen.V64.VectorEditor.Model -> Evergreen.V74.VectorEditor.Model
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
    , picking = old.picking
    , space = Evergreen.V74.Paint.Types.Rgb
    , channels = Evergreen.V74.VectorEditor.init.channels
    , pickingColor = False
    , sliding = False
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


migrate_Music_Download : Evergreen.V70.Music.Download -> Evergreen.V70.Music.Download
migrate_Music_Download old =
    { number = old.number
    , title = old.title
    , artist = old.artist
    , licence = old.licence
    , url = old.url
    }


migrate_Music_Playback : Evergreen.V70.Music.Playback -> Evergreen.V70.Music.Playback
migrate_Music_Playback old =
    { from = old.from
    , position = Quantity.unsafe (Quantity.unwrap old.position)
    , since = old.since
    }


migrate_Music_Screen : Evergreen.V70.Music.Screen -> Evergreen.V70.Music.Screen
migrate_Music_Screen old =
    case old of
        Evergreen.V70.Music.LibraryScreen ->
            Evergreen.V70.Music.LibraryScreen

        Evergreen.V70.Music.FindScreen ->
            Evergreen.V70.Music.FindScreen


migrate_Music_Song : Evergreen.V70.Music.Song -> Evergreen.V70.Music.Song
migrate_Music_Song old =
    { id = old.id
    , title = old.title
    , artist = old.artist
    , licence = old.licence
    , url = old.url
    , file = old.file
    }


migrate_Paint_Canvas : Evergreen.V71.Paint.Canvas -> Evergreen.V74.Paint.Canvas
migrate_Paint_Canvas old =
    { width = old.width
    , height = old.height
    , chunks = old.chunks
    }


migrate_Paint_Saved : Evergreen.V71.Paint.Saved -> Evergreen.V74.Paint.Saved
migrate_Paint_Saved old =
    old


migrate_Paint_Stroke : Evergreen.V71.Paint.Stroke -> Evergreen.V74.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }


migrate_Paint_Types_Space : Evergreen.V71.Paint.Types.Space -> Evergreen.V74.Paint.Types.Space
migrate_Paint_Types_Space old =
    case old of
        Evergreen.V71.Paint.Types.Rgb ->
            Evergreen.V74.Paint.Types.Rgb

        Evergreen.V71.Paint.Types.Hsl ->
            Evergreen.V74.Paint.Types.Hsl

        Evergreen.V71.Paint.Types.Hsv ->
            Evergreen.V74.Paint.Types.Hsv

        Evergreen.V71.Paint.Types.Lab ->
            Evergreen.V74.Paint.Types.Lab


migrate_Paint_Types_Tool : Evergreen.V71.Paint.Types.Tool -> Evergreen.V74.Paint.Types.Tool
migrate_Paint_Types_Tool old =
    case old of
        Evergreen.V71.Paint.Types.Pen ->
            Evergreen.V74.Paint.Types.Pen

        Evergreen.V71.Paint.Types.Fill ->
            Evergreen.V74.Paint.Types.Fill


migrate_PictureZoom_Zoom : Evergreen.V73.PictureZoom.Zoom -> Evergreen.V74.PictureZoom.Zoom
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


migrate_Replay_LogPage : Evergreen.V72.Replay.LogPage -> Evergreen.V74.Replay.LogPage
migrate_Replay_LogPage old =
    { reader = old.reader
    , newer = old.newer
    , start = old.start
    }


migrate_Replay_Stepper_Stepper : Evergreen.V72.Replay.Stepper.Stepper -> Evergreen.V74.Replay.Stepper.Stepper
migrate_Replay_Stepper_Stepper old =
    Evergreen.V74.Replay.Stepper.empty


migrate_Ui_UiState : (old_id -> new_id) -> Evergreen.V71.Ui.UiState old_id -> Evergreen.V71.Ui.UiState new_id
migrate_Ui_UiState migrate_id old =
    case old of
        Evergreen.V71.Ui.UiState w3_x0 ->
            Evergreen.V71.Ui.UiState
                (SeqDict.fromList
                    (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, w3_p1_v )) (SeqDict.toList w3_x0))
                )


migrate_Music_Types_UiId : Evergreen.V69.Music.Types.UiId -> Evergreen.V69.Music.Types.UiId
migrate_Music_Types_UiId old =
    case old of
        Evergreen.V69.Music.Types.LibraryButton ->
            Evergreen.V69.Music.Types.LibraryButton

        Evergreen.V69.Music.Types.FindButton ->
            Evergreen.V69.Music.Types.FindButton

        Evergreen.V69.Music.Types.AddressInput ->
            Evergreen.V69.Music.Types.AddressInput

        Evergreen.V69.Music.Types.AddButton ->
            Evergreen.V69.Music.Types.AddButton

        Evergreen.V69.Music.Types.PreviousButton ->
            Evergreen.V69.Music.Types.PreviousButton

        Evergreen.V69.Music.Types.PlayButton ->
            Evergreen.V69.Music.Types.PlayButton

        Evergreen.V69.Music.Types.NextButton ->
            Evergreen.V69.Music.Types.NextButton

        Evergreen.V69.Music.Types.SeekBar ->
            Evergreen.V69.Music.Types.SeekBar

        Evergreen.V69.Music.Types.LibraryViewport ->
            Evergreen.V69.Music.Types.LibraryViewport

        Evergreen.V69.Music.Types.SongButton w3_x0 ->
            Evergreen.V69.Music.Types.SongButton w3_x0

        Evergreen.V69.Music.Types.RemoveButton w3_x0 ->
            Evergreen.V69.Music.Types.RemoveButton w3_x0

        Evergreen.V69.Music.Types.SearchInput ->
            Evergreen.V69.Music.Types.SearchInput

        Evergreen.V69.Music.Types.SearchButton ->
            Evergreen.V69.Music.Types.SearchButton

        Evergreen.V69.Music.Types.BackButton ->
            Evergreen.V69.Music.Types.BackButton

        Evergreen.V69.Music.Types.FindViewport ->
            Evergreen.V69.Music.Types.FindViewport

        Evergreen.V69.Music.Types.AlbumButton w3_x0 ->
            Evergreen.V69.Music.Types.AlbumButton w3_x0

        Evergreen.V69.Music.Types.TrackButton w3_x0 ->
            Evergreen.V69.Music.Types.TrackButton w3_x0

        Evergreen.V69.Music.Types.AddAllButton ->
            Evergreen.V69.Music.Types.AddAllButton


migrate_Paint_Types_UiId : Evergreen.V71.Paint.Types.UiId -> Evergreen.V74.Paint.Types.UiId
migrate_Paint_Types_UiId old =
    case old of
        Evergreen.V71.Paint.Types.ClearButton ->
            Evergreen.V74.Paint.Types.ClearButton

        Evergreen.V71.Paint.Types.UndoButton ->
            Evergreen.V74.Paint.Types.UndoButton

        Evergreen.V71.Paint.Types.RedoButton ->
            Evergreen.V74.Paint.Types.RedoButton

        Evergreen.V71.Paint.Types.Canvas ->
            Evergreen.V74.Paint.Types.Canvas

        Evergreen.V71.Paint.Types.ColorButton w3_x0 ->
            Evergreen.V74.Paint.Types.ColorButton w3_x0

        Evergreen.V71.Paint.Types.TransparentButton ->
            Evergreen.V74.Paint.Types.TransparentButton

        Evergreen.V71.Paint.Types.BrushButton w3_x0 ->
            Evergreen.V74.Paint.Types.BrushButton w3_x0

        Evergreen.V71.Paint.Types.ToolButton w3_x0 ->
            Evergreen.V74.Paint.Types.ToolButton (migrate_Paint_Types_Tool w3_x0)

        Evergreen.V71.Paint.Types.SizeInput ->
            Evergreen.V74.Paint.Types.SizeInput

        Evergreen.V71.Paint.Types.ResizeButton ->
            Evergreen.V74.Paint.Types.ResizeButton

        Evergreen.V71.Paint.Types.SaveButton ->
            Evergreen.V74.Paint.Types.SaveButton

        Evergreen.V71.Paint.Types.NameInput ->
            Evergreen.V74.Paint.Types.NameInput

        Evergreen.V71.Paint.Types.LoadButton ->
            Evergreen.V74.Paint.Types.LoadButton

        Evergreen.V71.Paint.Types.PicturesViewport ->
            Evergreen.V74.Paint.Types.PicturesViewport

        Evergreen.V71.Paint.Types.SavedButton w3_x0 ->
            Evergreen.V74.Paint.Types.SavedButton w3_x0

        Evergreen.V71.Paint.Types.RevertButton w3_x0 ->
            Evergreen.V74.Paint.Types.RevertButton w3_x0

        Evergreen.V71.Paint.Types.DeleteButton w3_x0 ->
            Evergreen.V74.Paint.Types.DeleteButton w3_x0

        Evergreen.V71.Paint.Types.UsagesViewport ->
            Evergreen.V74.Paint.Types.UsagesViewport

        Evergreen.V71.Paint.Types.UsageButton w3_x0 ->
            Evergreen.V74.Paint.Types.UsageButton w3_x0

        Evergreen.V71.Paint.Types.SpriteButton w3_x0 w3_x1 ->
            Evergreen.V74.Paint.Types.SpriteButton w3_x0 w3_x1

        Evergreen.V71.Paint.Types.ColorSlider w3_x0 ->
            Evergreen.V74.Paint.Types.ColorSlider w3_x0

        Evergreen.V71.Paint.Types.SpaceButton w3_x0 ->
            Evergreen.V74.Paint.Types.SpaceButton (migrate_Paint_Types_Space w3_x0)

        Evergreen.V71.Paint.Types.PickButton ->
            Evergreen.V74.Paint.Types.PickButton

        Evergreen.V71.Paint.Types.ZoomOutButton ->
            Evergreen.V74.Paint.Types.ZoomOutButton

        Evergreen.V71.Paint.Types.ZoomInButton ->
            Evergreen.V74.Paint.Types.ZoomInButton

        Evergreen.V71.Paint.Types.ActualSizeButton ->
            Evergreen.V74.Paint.Types.ActualSizeButton

        Evergreen.V71.Paint.Types.FitButton ->
            Evergreen.V74.Paint.Types.FitButton


migrate_UiId_LazyKey : Evergreen.V73.UiId.LazyKey -> Evergreen.V74.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V73.UiId.Restored ->
            Evergreen.V74.UiId.Restored


migrate_VectorEditor_Types_UiId : Evergreen.V69.VectorEditor.Types.UiId -> Evergreen.V74.VectorEditor.Types.UiId
migrate_VectorEditor_Types_UiId old =
    case old of
        Evergreen.V69.VectorEditor.Types.Canvas ->
            Evergreen.V74.VectorEditor.Types.Canvas

        Evergreen.V69.VectorEditor.Types.UndoButton ->
            Evergreen.V74.VectorEditor.Types.UndoButton

        Evergreen.V69.VectorEditor.Types.RedoButton ->
            Evergreen.V74.VectorEditor.Types.RedoButton

        Evergreen.V69.VectorEditor.Types.AddLayerButton ->
            Evergreen.V74.VectorEditor.Types.AddLayerButton

        Evergreen.V69.VectorEditor.Types.DuplicateButton ->
            Evergreen.V74.VectorEditor.Types.DuplicateButton

        Evergreen.V69.VectorEditor.Types.MirrorButton ->
            Evergreen.V74.VectorEditor.Types.MirrorButton

        Evergreen.V69.VectorEditor.Types.LayersViewport ->
            Evergreen.V74.VectorEditor.Types.LayersViewport

        Evergreen.V69.VectorEditor.Types.IconSizeButton w3_x0 ->
            Evergreen.V74.VectorEditor.Types.IconSizeButton w3_x0

        Evergreen.V69.VectorEditor.Types.LayerButton w3_x0 ->
            Evergreen.V74.VectorEditor.Types.LayerButton w3_x0

        Evergreen.V69.VectorEditor.Types.MoveLayerUpButton w3_x0 ->
            Evergreen.V74.VectorEditor.Types.MoveLayerUpButton w3_x0

        Evergreen.V69.VectorEditor.Types.MoveLayerDownButton w3_x0 ->
            Evergreen.V74.VectorEditor.Types.MoveLayerDownButton w3_x0

        Evergreen.V69.VectorEditor.Types.RemoveLayerButton w3_x0 ->
            Evergreen.V74.VectorEditor.Types.RemoveLayerButton w3_x0

        Evergreen.V69.VectorEditor.Types.ColorButton w3_x0 ->
            Evergreen.V74.VectorEditor.Types.ColorButton w3_x0

        Evergreen.V69.VectorEditor.Types.SaveButton ->
            Evergreen.V74.VectorEditor.Types.SaveButton

        Evergreen.V69.VectorEditor.Types.NameInput ->
            Evergreen.V74.VectorEditor.Types.NameInput

        Evergreen.V69.VectorEditor.Types.LoadButton ->
            Evergreen.V74.VectorEditor.Types.LoadButton

        Evergreen.V69.VectorEditor.Types.SavedViewport ->
            Evergreen.V74.VectorEditor.Types.SavedViewport

        Evergreen.V69.VectorEditor.Types.SavedButton w3_x0 ->
            Evergreen.V74.VectorEditor.Types.SavedButton w3_x0

        Evergreen.V69.VectorEditor.Types.DeleteSavedButton w3_x0 ->
            Evergreen.V74.VectorEditor.Types.DeleteSavedButton w3_x0

        Evergreen.V69.VectorEditor.Types.RevertButton w3_x0 ->
            Evergreen.V74.VectorEditor.Types.RevertButton w3_x0

        Evergreen.V69.VectorEditor.Types.UsagesViewport ->
            Evergreen.V74.VectorEditor.Types.UsagesViewport

        Evergreen.V69.VectorEditor.Types.UsageButton w3_x0 ->
            Evergreen.V74.VectorEditor.Types.UsageButton w3_x0


migrate_VectorEditor_EditorState : Evergreen.V64.VectorEditor.EditorState -> Evergreen.V74.VectorEditor.EditorState
migrate_VectorEditor_EditorState old =
    { layers = List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_VectorEditor_Layer w3_t2_1 )) old.layers
    , currentLayer = old.currentLayer
    , selectedNodes = List.map migrate_VectorEditor_NodeId old.selectedNodes
    }


migrate_VectorEditor_NodeId : Evergreen.V64.VectorEditor.NodeId -> Evergreen.V74.VectorEditor.NodeId
migrate_VectorEditor_NodeId old =
    old


migrate_PictureZoom_Leaving : Evergreen.V73.PictureZoom.Leaving -> Evergreen.V74.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V73.PictureZoom.Placement -> Evergreen.V74.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V73.PictureZoom.State -> Evergreen.V74.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V73.PictureZoom.Fetching w3_x0 ->
            Evergreen.V74.PictureZoom.Fetching w3_x0

        Evergreen.V73.PictureZoom.Decoding w3_x0 ->
            Evergreen.V74.PictureZoom.Decoding w3_x0

        Evergreen.V73.PictureZoom.Shown w3_x0 ->
            Evergreen.V74.PictureZoom.Shown w3_x0

        Evergreen.V73.PictureZoom.Failed ->
            Evergreen.V74.PictureZoom.Failed


migrate_VectorEditor_Layer : Evergreen.V64.VectorEditor.Layer -> Evergreen.V74.VectorEditor.Layer
migrate_VectorEditor_Layer old =
    (\w3_r1 ->
        { paths = List.map (List.map migrate_VectorEditor_Shape_Node) w3_r1.paths
        , color = w3_r1.color
        , modifiers = []
        }
    )
        old


migrate_VectorEditor_Shape_Node : Evergreen.V64.VectorEditor.Node -> Evergreen.V74.VectorEditor.Shape.Node
migrate_VectorEditor_Shape_Node old =
    { position = old.position
    , handlePrevious = old.handlePrevious
    , handleNext = old.handleNext
    }


migrate_Display_Display : Evergreen.V64.Display.Display -> Evergreen.V74.Display.Display
migrate_Display_Display old =
    { id = old.id
    , name = old.name
    , position = migrate_Coord_Coord old.position
    , size = migrate_Coord_Coord old.size
    , sizeMm = old.sizeMm
    , refreshHz = 60
    , chosenScale = Nothing
    }


migrate_Coord_Coord : Evergreen.V64.Coord.Coord old_units -> Evergreen.V64.Coord.Coord new_units
migrate_Coord_Coord old =
    (\( w3_t1_0, w3_t1_1 ) -> ( Quantity.unsafe (Quantity.unwrap w3_t1_0), Quantity.unsafe (Quantity.unwrap w3_t1_1) ))
        old


migrate_SystemInfo_Model : Evergreen.V73.SystemInfo.Model -> Evergreen.V74.SystemInfo.Model
migrate_SystemInfo_Model old =
    { tab = migrate_SystemInfo_Types_Tab old.tab
    , period = migrate_SystemInfo_Types_Period old.period
    , lastDay = old.lastDay
    , drag = Nothing
    }


migrate_SystemInfo_Types_Period : Evergreen.V73.SystemInfo.Types.Period -> Evergreen.V74.SystemInfo.Types.Period
migrate_SystemInfo_Types_Period old =
    case old of
        Evergreen.V73.SystemInfo.Types.OneDay ->
            Evergreen.V74.SystemInfo.Types.OneDay

        Evergreen.V73.SystemInfo.Types.SevenDays ->
            Evergreen.V74.SystemInfo.Types.SevenDays

        Evergreen.V73.SystemInfo.Types.ThirtyDays ->
            Evergreen.V74.SystemInfo.Types.ThirtyDays

        Evergreen.V73.SystemInfo.Types.AllTime ->
            Evergreen.V74.SystemInfo.Types.AllTime


migrate_SystemInfo_Types_Tab : Evergreen.V73.SystemInfo.Types.Tab -> Evergreen.V74.SystemInfo.Types.Tab
migrate_SystemInfo_Types_Tab old =
    case old of
        Evergreen.V73.SystemInfo.Types.ComputerTab ->
            Evergreen.V74.SystemInfo.Types.ComputerTab

        Evergreen.V73.SystemInfo.Types.ActiveTimeTab ->
            Evergreen.V74.SystemInfo.Types.ActiveTimeTab


migrate_AtChat_Types_UiId : Evergreen.V69.AtChat.Types.UiId -> Evergreen.V74.AtChat.Types.UiId
migrate_AtChat_Types_UiId old =
    case old of
        Evergreen.V69.AtChat.Types.EmailInput ->
            Evergreen.V74.AtChat.Types.EmailInput

        Evergreen.V69.AtChat.Types.CodeInput ->
            Evergreen.V74.AtChat.Types.CodeInput

        Evergreen.V69.AtChat.Types.NameInput ->
            Evergreen.V74.AtChat.Types.NameInput

        Evergreen.V69.AtChat.Types.SubmitButton ->
            Evergreen.V74.AtChat.Types.SubmitButton

        Evergreen.V69.AtChat.Types.StartOverButton ->
            Evergreen.V74.AtChat.Types.StartOverButton

        Evergreen.V69.AtChat.Types.ChannelButton w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Types.EmailInput

        Evergreen.V69.AtChat.Types.DmButton w3_x0 ->
            Evergreen.V74.AtChat.Types.EmailInput

        Evergreen.V69.AtChat.Types.BackButton ->
            Evergreen.V74.AtChat.Types.BackButton

        Evergreen.V69.AtChat.Types.OlderMessagesButton ->
            Evergreen.V74.AtChat.Types.OlderMessagesButton

        Evergreen.V69.AtChat.Types.MessageInput ->
            Evergreen.V74.AtChat.Types.MessageInput

        Evergreen.V69.AtChat.Types.SendButton ->
            Evergreen.V74.AtChat.Types.SendButton

        Evergreen.V69.AtChat.Types.CancelButton ->
            Evergreen.V74.AtChat.Types.CancelButton

        Evergreen.V69.AtChat.Types.SidebarViewport ->
            Evergreen.V74.AtChat.Types.SidebarViewport

        Evergreen.V69.AtChat.Types.MessagesViewport ->
            Evergreen.V74.AtChat.Types.MessagesViewport

        Evergreen.V69.AtChat.Types.MessageLink w3_x0 ->
            Evergreen.V74.AtChat.Types.MessageLink w3_x0

        Evergreen.V69.AtChat.Types.MessageHover w3_x0 ->
            Evergreen.V74.AtChat.Types.MessageHover w3_x0

        Evergreen.V69.AtChat.Types.ReplyButton w3_x0 ->
            Evergreen.V74.AtChat.Types.ReplyButton w3_x0

        Evergreen.V69.AtChat.Types.ThreadButton w3_x0 ->
            Evergreen.V74.AtChat.Types.ThreadButton w3_x0

        Evergreen.V69.AtChat.Types.EditButton w3_x0 ->
            Evergreen.V74.AtChat.Types.EditButton w3_x0

        Evergreen.V69.AtChat.Types.DeleteButton w3_x0 ->
            Evergreen.V74.AtChat.Types.DeleteButton w3_x0

        Evergreen.V69.AtChat.Types.QuickReaction w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Types.QuickReaction w3_x0 w3_x1

        Evergreen.V69.AtChat.Types.ReactionButton w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Types.ReactionButton w3_x0 w3_x1

        Evergreen.V69.AtChat.Types.PictureButton w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Types.PictureButton w3_x0 w3_x1

        Evergreen.V69.AtChat.Types.SearchInput ->
            Evergreen.V74.AtChat.Types.SearchInput

        Evergreen.V69.AtChat.Types.ThreadListButton w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Types.EmailInput

        Evergreen.V69.AtChat.Types.DmThreadListButton w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Types.EmailInput

        Evergreen.V69.AtChat.Types.PrivateKeyInput ->
            Evergreen.V74.AtChat.Types.PrivateKeyInput

        Evergreen.V69.AtChat.Types.PrivateKeyButton ->
            Evergreen.V74.AtChat.Types.PrivateKeyButton

        Evergreen.V69.AtChat.Types.AcceptE2eeButton ->
            Evergreen.V74.AtChat.Types.AcceptE2eeButton

        Evergreen.V69.AtChat.Types.DeclineE2eeButton ->
            Evergreen.V74.AtChat.Types.DeclineE2eeButton

        Evergreen.V69.AtChat.Types.CancelE2eeButton ->
            Evergreen.V74.AtChat.Types.CancelE2eeButton

        Evergreen.V69.AtChat.Types.RequestE2eeButton ->
            Evergreen.V74.AtChat.Types.RequestE2eeButton

        Evergreen.V69.AtChat.Types.AttachButton ->
            Evergreen.V74.AtChat.Types.AttachButton

        Evergreen.V69.AtChat.Types.RemoveAttachmentButton w3_x0 ->
            Evergreen.V74.AtChat.Types.RemoveAttachmentButton w3_x0

        Evergreen.V69.AtChat.Types.CallButton ->
            Evergreen.V74.AtChat.Types.CallButton

        Evergreen.V69.AtChat.Types.MicrophoneButton ->
            Evergreen.V74.AtChat.Types.MicrophoneButton

        Evergreen.V69.AtChat.Types.CallVideoButton w3_x0 ->
            Evergreen.V74.AtChat.Types.CallVideoButton w3_x0

        Evergreen.V69.AtChat.Types.EditInput ->
            Evergreen.V74.AtChat.Types.EditInput

        Evergreen.V69.AtChat.Types.SaveEditButton ->
            Evergreen.V74.AtChat.Types.SaveEditButton

        Evergreen.V69.AtChat.Types.CancelEditButton ->
            Evergreen.V74.AtChat.Types.CancelEditButton

        Evergreen.V69.AtChat.Types.JumpButton w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Types.JumpButton w3_x0 w3_x1

        Evergreen.V69.AtChat.Types.AuthorButton w3_x0 ->
            Evergreen.V74.AtChat.Types.AuthorButton w3_x0

        Evergreen.V69.AtChat.Types.CopyButton w3_x0 ->
            Evergreen.V74.AtChat.Types.CopyButton w3_x0

        Evergreen.V69.AtChat.Types.UnreadButton w3_x0 ->
            Evergreen.V74.AtChat.Types.UnreadButton w3_x0

        Evergreen.V69.AtChat.Types.SuggestionButton w3_x0 ->
            Evergreen.V74.AtChat.Types.SuggestionButton w3_x0

        Evergreen.V69.AtChat.Types.NewMessagesButton ->
            Evergreen.V74.AtChat.Types.NewMessagesButton


migrate_SystemInfo_Types_UiId : Evergreen.V73.SystemInfo.Types.UiId -> Evergreen.V74.SystemInfo.Types.UiId
migrate_SystemInfo_Types_UiId old =
    case old of
        Evergreen.V73.SystemInfo.Types.RowsViewport ->
            Evergreen.V74.SystemInfo.Types.RowsViewport

        Evergreen.V73.SystemInfo.Types.TabButton w3_x0 ->
            Evergreen.V74.SystemInfo.Types.TabButton (migrate_SystemInfo_Types_Tab w3_x0)

        Evergreen.V73.SystemInfo.Types.ActiveTimeViewport ->
            Evergreen.V74.SystemInfo.Types.ActiveTimeViewport

        Evergreen.V73.SystemInfo.Types.PeriodButton w3_x0 ->
            Evergreen.V74.SystemInfo.Types.PeriodButton (migrate_SystemInfo_Types_Period w3_x0)

        Evergreen.V73.SystemInfo.Types.EarlierButton ->
            Evergreen.V74.SystemInfo.Types.EarlierButton

        Evergreen.V73.SystemInfo.Types.LaterButton ->
            Evergreen.V74.SystemInfo.Types.LaterButton

        Evergreen.V73.SystemInfo.Types.DayBar w3_x0 ->
            Evergreen.V74.SystemInfo.Types.DayBar w3_x0


migrate_AtChat_Model : Evergreen.V71.AtChat.Model -> Evergreen.V74.AtChat.Model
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
    , toggledServers = SeqSet.empty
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


migrate_AtChat_CallVideoId : Evergreen.V71.AtChat.CallVideoId -> Evergreen.V74.AtChat.CallVideoId
migrate_AtChat_CallVideoId old =
    { sender = old.sender
    , source = migrate_AtChat_CallVideoSource old.source
    }


migrate_AtChat_Connection : Evergreen.V71.AtChat.Connection -> Evergreen.V74.AtChat.Connection
migrate_AtChat_Connection old =
    case old of
        Evergreen.V71.AtChat.Disconnected w3_x0 ->
            Evergreen.V74.AtChat.Disconnected w3_x0

        Evergreen.V71.AtChat.WaitingForId ->
            Evergreen.V74.AtChat.WaitingForId

        Evergreen.V71.AtChat.Connecting ->
            Evergreen.V74.AtChat.Connecting

        Evergreen.V71.AtChat.Connected ->
            Evergreen.V74.AtChat.Connected

        Evergreen.V71.AtChat.Outdated w3_x0 ->
            Evergreen.V74.AtChat.Outdated w3_x0


migrate_AtChat_Decrypted : Evergreen.V71.AtChat.Decrypted -> Evergreen.V74.AtChat.Decrypted
migrate_AtChat_Decrypted old =
    SeqDict.fromList
        (List.map
            (\( w3_p1_k, w3_p1_v ) ->
                ( migrate_AtChat_Encryption_EncryptedData w3_p1_k, Maybe.map migrate_AtChat_Content w3_p1_v )
            )
            (SeqDict.toList old)
        )


migrate_AtChat_MicrophoneState : Evergreen.V71.AtChat.MicrophoneState -> Evergreen.V74.AtChat.MicrophoneState
migrate_AtChat_MicrophoneState old =
    case old of
        Evergreen.V71.AtChat.MicrophoneOff w3_x0 ->
            Evergreen.V74.AtChat.MicrophoneOff w3_x0

        Evergreen.V71.AtChat.MicrophoneOn w3_x0 ->
            Evergreen.V74.AtChat.MicrophoneOn w3_x0


migrate_AtChat_PictureState : Evergreen.V71.AtChat.PictureState -> Evergreen.V74.AtChat.PictureState
migrate_AtChat_PictureState old =
    case old of
        Evergreen.V71.AtChat.PictureLoading ->
            Evergreen.V74.AtChat.PictureLoading

        Evergreen.V71.AtChat.PictureLoaded w3_x0 ->
            Evergreen.V74.AtChat.PictureLoaded w3_x0

        Evergreen.V71.AtChat.PictureFailed ->
            Evergreen.V74.AtChat.PictureFailed


migrate_AtChat_State : Evergreen.V71.AtChat.State -> Evergreen.V74.AtChat.State
migrate_AtChat_State old =
    case old of
        Evergreen.V71.AtChat.CheckingLogin ->
            Evergreen.V74.AtChat.CheckingLogin

        Evergreen.V71.AtChat.LoginForm w3_x0 ->
            Evergreen.V74.AtChat.LoginForm (migrate_AtChat_LoginStep w3_x0)

        Evergreen.V71.AtChat.LoggedIn w3_x0 ->
            Evergreen.V74.AtChat.LoggedIn (migrate_AtChat_LoggedInData w3_x0)


migrate_AtChat_CallVideoSource : Evergreen.V71.AtChat.CallVideoSource -> Evergreen.V74.AtChat.CallVideoSource
migrate_AtChat_CallVideoSource old =
    case old of
        Evergreen.V71.AtChat.Camera ->
            Evergreen.V74.AtChat.Camera

        Evergreen.V71.AtChat.Screen ->
            Evergreen.V74.AtChat.Screen


migrate_AtChat_Content : Evergreen.V71.AtChat.Content -> Evergreen.V74.AtChat.Content
migrate_AtChat_Content old =
    migrate_AtChat_Message_MessageContent migrate_AtChat_Id_Id migrate_AtChat_Id_Id old


migrate_AtChat_Encryption_EncryptedData :
    Evergreen.V59.AtChat.Encryption.EncryptedData old_a
    -> Evergreen.V59.AtChat.Encryption.EncryptedData new_a
migrate_AtChat_Encryption_EncryptedData old =
    case old of
        Evergreen.V59.AtChat.Encryption.EncryptedData w3_x0 ->
            Evergreen.V59.AtChat.Encryption.EncryptedData w3_x0


migrate_AtChat_LoggedInData : Evergreen.V71.AtChat.LoggedInData -> Evergreen.V74.AtChat.LoggedInData
migrate_AtChat_LoggedInData old =
    { local = migrate_AtChat_Local_Local migrate_AtChat_Protocol_LocalMsg migrate_AtChat_LocalState_LocalState old.local
    , selected = Nothing
    , thread = Maybe.map migrate_AtChat_Id_Id old.thread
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


migrate_AtChat_LoginStep : Evergreen.V71.AtChat.LoginStep -> Evergreen.V74.AtChat.LoginStep
migrate_AtChat_LoginStep old =
    case old of
        Evergreen.V71.AtChat.EnterEmail w3_x0 ->
            Evergreen.V74.AtChat.EnterEmail w3_x0

        Evergreen.V71.AtChat.EnterCode w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.EnterCode w3_x0 w3_x1

        Evergreen.V71.AtChat.EnterTwoFactorCode w3_x0 ->
            Evergreen.V74.AtChat.EnterTwoFactorCode w3_x0

        Evergreen.V71.AtChat.EnterName w3_x0 ->
            Evergreen.V74.AtChat.EnterName w3_x0


migrate_AtChat_Id_Id : Evergreen.V65.AtChat.Id.Id old_a -> Evergreen.V65.AtChat.Id.Id new_a
migrate_AtChat_Id_Id old =
    case old of
        Evergreen.V65.AtChat.Id.Id w3_x0 ->
            Evergreen.V65.AtChat.Id.Id w3_x0


migrate_AtChat_Message_MessageContent :
    (old_userId -> new_userId)
    -> (old_channelId -> new_channelId)
    -> Evergreen.V65.AtChat.Message.MessageContent old_userId old_channelId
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


migrate_AtChat_CallPeers : Evergreen.V71.AtChat.CallPeers -> Evergreen.V74.AtChat.CallPeers
migrate_AtChat_CallPeers old =
    SeqDict.fromList
        (List.map
            (\( w3_p1_k, w3_p1_v ) ->
                ( (\( w3_t2_0, w3_t2_1 ) -> ( migrate_AtChat_Id_Id w3_t2_0, w3_t2_1 )) w3_p1_k, w3_p1_v )
            )
            (SeqDict.toList old)
        )


migrate_AtChat_Composer : Evergreen.V71.AtChat.Composer -> Evergreen.V74.AtChat.Composer
migrate_AtChat_Composer old =
    { draft = old.draft
    , replyTo = old.replyTo
    , editing = Maybe.map migrate_AtChat_Edit old.editing
    , attachments = SeqDict.map (\_ -> migrate_AtChat_Attachment) old.attachments
    }


migrate_AtChat_ConversationId : Evergreen.V71.AtChat.ConversationId -> Evergreen.V74.AtChat.ConversationId
migrate_AtChat_ConversationId old =
    (\( w3_t1_0, w3_t1_1 ) ->
        ( Evergreen.V65.AtChat.Id.GuildOrDmId w3_t1_0
        , Maybe.map migrate_AtChat_Id_Id w3_t1_1
        )
    )
        old


migrate_AtChat_Mention : Evergreen.V71.AtChat.Mention -> Evergreen.V74.AtChat.Mention
migrate_AtChat_Mention old =
    { box = migrate_AtChat_Types_UiId old.box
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
    Evergreen.V65.AtChat.LocalState.LocalState
    -> Evergreen.V74.AtChat.LocalState.LocalState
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
    , discordGuilds =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Discord_Id w3_p1_k, migrate_AtChat_LocalState_DiscordFrontendGuild w3_p1_v )
                )
                (SeqDict.toList old.discordGuilds)
            )
    , dmChannels =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                (SeqDict.toList old.dmChannels)
            )
    , discordDmChannels =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Discord_Id w3_p1_k, w3_p1_v ))
                (SeqDict.toList old.discordDmChannels)
            )
    , slackWorkspaces =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Slack_Id w3_p1_k, migrate_AtChat_LocalState_SlackFrontendWorkspace w3_p1_v )
                )
                (SeqDict.toList old.slackWorkspaces)
            )
    , slackDmChannels =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Slack_Id w3_p1_k, migrate_AtChat_LocalState_SlackFrontendDmChannel w3_p1_v )
                )
                (SeqDict.toList old.slackDmChannels)
            )
    , joinGuildError = Maybe.map migrate_AtChat_LocalState_JoinGuildError old.joinGuildError
    , localUser = old.localUser
    , otherSessions = old.otherSessions
    , publicVapidKey = old.publicVapidKey
    , textEditor = old.textEditor
    }


migrate_AtChat_Protocol_LocalMsg : Evergreen.V65.AtChat.Protocol.LocalMsg -> Evergreen.V74.AtChat.Protocol.LocalMsg
migrate_AtChat_Protocol_LocalMsg old =
    case old of
        Evergreen.V65.AtChat.Protocol.LocalChange w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.LocalChange
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Protocol_LocalChange w3_x1)

        Evergreen.V65.AtChat.Protocol.ServerChange w3_x0 ->
            Evergreen.V74.AtChat.Protocol.ServerChange (migrate_AtChat_Protocol_ServerChange w3_x0)


migrate_AtChat_RichText_RichText :
    (old_userId -> new_userId)
    -> (old_channelId -> new_channelId)
    -> Evergreen.V65.AtChat.RichText.RichText old_userId old_channelId
    -> Evergreen.V65.AtChat.RichText.RichText new_userId new_channelId
migrate_AtChat_RichText_RichText migrate_userId migrate_channelId old =
    case old of
        Evergreen.V65.AtChat.RichText.UserMention w3_x0 ->
            Evergreen.V65.AtChat.RichText.UserMention (migrate_userId w3_x0)

        Evergreen.V65.AtChat.RichText.ChannelMention w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.RichText.ChannelMention
                (migrate_channelId w3_x0)
                (Maybe.map migrate_AtChat_Id_Id w3_x1)

        Evergreen.V65.AtChat.RichText.NormalText w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.RichText.NormalText w3_x0 w3_x1

        Evergreen.V65.AtChat.RichText.Bold w3_x0 ->
            Evergreen.V65.AtChat.RichText.Bold
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x0)

        Evergreen.V65.AtChat.RichText.Italic w3_x0 ->
            Evergreen.V65.AtChat.RichText.Italic
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x0)

        Evergreen.V65.AtChat.RichText.Underline w3_x0 ->
            Evergreen.V65.AtChat.RichText.Underline
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x0)

        Evergreen.V65.AtChat.RichText.Strikethrough w3_x0 ->
            Evergreen.V65.AtChat.RichText.Strikethrough
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x0)

        Evergreen.V65.AtChat.RichText.Spoiler w3_x0 ->
            Evergreen.V65.AtChat.RichText.Spoiler
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x0)

        Evergreen.V65.AtChat.RichText.BlockQuote w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.RichText.BlockQuote
                w3_x0
                (List.map (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x1)

        Evergreen.V65.AtChat.RichText.Heading w3_x0 w3_x1 w3_x2 ->
            Evergreen.V65.AtChat.RichText.Heading
                w3_x0
                w3_x1
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x2)

        Evergreen.V65.AtChat.RichText.Hyperlink w3_x0 ->
            Evergreen.V65.AtChat.RichText.Hyperlink w3_x0

        Evergreen.V65.AtChat.RichText.MarkdownLink w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.RichText.MarkdownLink w3_x0 w3_x1

        Evergreen.V65.AtChat.RichText.InlineCode w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.RichText.InlineCode w3_x0 w3_x1

        Evergreen.V65.AtChat.RichText.CodeBlock w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.RichText.CodeBlock w3_x0 w3_x1

        Evergreen.V65.AtChat.RichText.AttachedFile w3_x0 ->
            Evergreen.V65.AtChat.RichText.AttachedFile (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V65.AtChat.RichText.EscapedChar w3_x0 ->
            Evergreen.V65.AtChat.RichText.EscapedChar w3_x0

        Evergreen.V65.AtChat.RichText.Sticker w3_x0 ->
            Evergreen.V65.AtChat.RichText.Sticker (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V65.AtChat.RichText.CustomEmoji w3_x0 ->
            Evergreen.V65.AtChat.RichText.CustomEmoji (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V65.AtChat.RichText.BulletPoint w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.RichText.BulletPoint
                w3_x0
                (migrate_Nonempty_Nonempty
                    (List.map (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId))
                    w3_x1
                )

        Evergreen.V65.AtChat.RichText.Timestamp w3_x0 ->
            Evergreen.V65.AtChat.RichText.Timestamp w3_x0


migrate_Nonempty_Nonempty :
    (old_a -> new_a)
    -> Evergreen.V59.Nonempty.Nonempty old_a
    -> Evergreen.V59.Nonempty.Nonempty new_a
migrate_Nonempty_Nonempty migrate_a old =
    case old of
        Evergreen.V59.Nonempty.Nonempty w3_x0 w3_x1 ->
            Evergreen.V59.Nonempty.Nonempty (migrate_a w3_x0) (List.map migrate_a w3_x1)


migrate_AtChat_Attachment : Evergreen.V71.AtChat.Attachment -> Evergreen.V74.AtChat.Attachment
migrate_AtChat_Attachment old =
    { name = old.name
    , mimeType = old.mimeType
    , size = old.size
    , imageSize = old.imageSize
    , key = old.key
    , upload = old.upload
    , state = migrate_AtChat_UploadState old.state
    }


migrate_AtChat_Edit : Evergreen.V71.AtChat.Edit -> Evergreen.V74.AtChat.Edit
migrate_AtChat_Edit old =
    { number = old.number
    , text = old.text
    }


migrate_AtChat_Discord_Id : Evergreen.V59.AtChat.Discord.Id old_idType -> Evergreen.V59.AtChat.Discord.Id new_idType
migrate_AtChat_Discord_Id old =
    case old of
        Evergreen.V59.AtChat.Discord.Id w3_x0 ->
            Evergreen.V59.AtChat.Discord.Id w3_x0


migrate_AtChat_LocalState_AdminStatus :
    Evergreen.V65.AtChat.LocalState.AdminStatus
    -> Evergreen.V74.AtChat.LocalState.AdminStatus
migrate_AtChat_LocalState_AdminStatus old =
    case old of
        Evergreen.V65.AtChat.LocalState.IsAdmin w3_x0 ->
            Evergreen.V74.AtChat.LocalState.IsAdmin (migrate_AtChat_LocalState_AdminData w3_x0)

        Evergreen.V65.AtChat.LocalState.IsAdminButDataNotLoaded ->
            Evergreen.V74.AtChat.LocalState.IsAdminButDataNotLoaded

        Evergreen.V65.AtChat.LocalState.IsNotAdmin ->
            Evergreen.V74.AtChat.LocalState.IsNotAdmin


migrate_AtChat_LocalState_DiscordFrontendGuild :
    Evergreen.V65.AtChat.LocalState.DiscordFrontendGuild
    -> Evergreen.V74.AtChat.LocalState.DiscordFrontendGuild
migrate_AtChat_LocalState_DiscordFrontendGuild old =
    { name = old.name
    , icon = old.icon
    , channels =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Discord_Id w3_p1_k, migrate_AtChat_LocalState_DiscordFrontendChannel w3_p1_v )
                )
                (SeqDict.toList old.channels)
            )
    , categories =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Discord_Id w3_p1_k, migrate_AtChat_LocalState_DiscordCategory w3_p1_v )
                )
                (SeqDict.toList old.categories)
            )
    , membersAndOwner =
        migrate_AtChat_MembersAndOwner_MembersAndOwner
            migrate_AtChat_Discord_Id
            (\w3_r2 ->
                { joinedAt = w3_r2.joinedAt
                , roles = SeqSet.fromList (List.map migrate_AtChat_Discord_Id (SeqSet.toList w3_r2.roles))
                }
            )
            old.membersAndOwner
    , stickers = SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList old.stickers))
    , customEmojis = SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList old.customEmojis))
    , roles =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Discord_Id w3_p1_k, migrate_AtChat_LocalState_DiscordRole w3_p1_v )
                )
                (SeqDict.toList old.roles)
            )
    , lastTypedAt =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Discord_Id w3_p1_k
                    , migrate_AtChat_Thread_LastTypedAt migrate_AtChat_Discord_Id w3_p1_v
                    )
                )
                (SeqDict.toList old.lastTypedAt)
            )
    }


migrate_AtChat_LocalState_FrontendGuild :
    Evergreen.V65.AtChat.LocalState.FrontendGuild
    -> Evergreen.V74.AtChat.LocalState.FrontendGuild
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
    Evergreen.V65.AtChat.LocalState.JoinGuildError
    -> Evergreen.V74.AtChat.LocalState.JoinGuildError
migrate_AtChat_LocalState_JoinGuildError old =
    case old of
        Evergreen.V65.AtChat.LocalState.AlreadyJoined ->
            Evergreen.V74.AtChat.LocalState.AlreadyJoined

        Evergreen.V65.AtChat.LocalState.InviteIsInvalid ->
            Evergreen.V74.AtChat.LocalState.InviteIsInvalid

        Evergreen.V65.AtChat.LocalState.YouAreBanned ->
            Evergreen.V74.AtChat.LocalState.YouAreBanned


migrate_AtChat_LocalState_SlackFrontendDmChannel :
    Evergreen.V65.AtChat.LocalState.SlackFrontendDmChannel
    -> Evergreen.V74.AtChat.LocalState.SlackFrontendDmChannel
migrate_AtChat_LocalState_SlackFrontendDmChannel old =
    { teamId = migrate_AtChat_Slack_Id old.teamId
    , members = migrate_NonemptySet_NonemptySet migrate_AtChat_Slack_Id old.members
    , messages = migrate_AtChat_MessageArray_MessageArray migrate_AtChat_Slack_Id migrate_AtChat_Slack_Id old.messages
    , visibleMessages = migrate_AtChat_VisibleMessages_VisibleMessages old.visibleMessages
    , threads =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v )) (SeqDict.toList old.threads))
    }


migrate_AtChat_LocalState_SlackFrontendWorkspace :
    Evergreen.V65.AtChat.LocalState.SlackFrontendWorkspace
    -> Evergreen.V74.AtChat.LocalState.SlackFrontendWorkspace
migrate_AtChat_LocalState_SlackFrontendWorkspace old =
    { name = old.name
    , icon = old.icon
    , channels =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Slack_Id w3_p1_k, migrate_AtChat_LocalState_SlackFrontendChannel w3_p1_v )
                )
                (SeqDict.toList old.channels)
            )
    , customEmojis = SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList old.customEmojis))
    }


migrate_AtChat_Slack_Id : Evergreen.V59.AtChat.Slack.Id old_a -> Evergreen.V59.AtChat.Slack.Id new_a
migrate_AtChat_Slack_Id old =
    case old of
        Evergreen.V59.AtChat.Slack.Id w3_x0 ->
            Evergreen.V59.AtChat.Slack.Id w3_x0


migrate_AtChat_Protocol_LocalChange :
    Evergreen.V65.AtChat.Protocol.LocalChange
    -> Evergreen.V74.AtChat.Protocol.LocalChange
migrate_AtChat_Protocol_LocalChange old =
    case old of
        Evergreen.V65.AtChat.Protocol.Local_Invalid ->
            Evergreen.V74.AtChat.Protocol.Local_Invalid

        Evergreen.V65.AtChat.Protocol.Local_Admin w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_Admin (migrate_AtChat_Pages_Admin_AdminChange w3_x0)

        Evergreen.V65.AtChat.Protocol.Local_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V74.AtChat.Protocol.Local_SendMessage
                w3_x0
                w3_x1
                w3_x2
                w3_x3
                w3_x4
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x5)
                    )
                )
                w3_x6

        Evergreen.V65.AtChat.Protocol.Local_Discord_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V74.AtChat.Protocol.Local_Discord_SendMessage
                w3_x0
                w3_x1
                w3_x2
                w3_x3
                w3_x4
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x5)
                    )
                )

        Evergreen.V65.AtChat.Protocol.Local_Slack_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V74.AtChat.Protocol.Local_Slack_SendMessage
                w3_x0
                w3_x1
                w3_x2
                w3_x3
                w3_x4
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x5)
                    )
                )

        Evergreen.V65.AtChat.Protocol.Local_Slack_SendEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V74.AtChat.Protocol.Local_Slack_SendEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4

        Evergreen.V65.AtChat.Protocol.Local_Slack_UnlinkUser w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_Slack_UnlinkUser (migrate_AtChat_Slack_Id w3_x0)

        Evergreen.V65.AtChat.Protocol.Local_Slack_ReloadUser w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_Slack_ReloadUser (migrate_AtChat_Slack_Id w3_x0)

        Evergreen.V65.AtChat.Protocol.Local_NewChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Local_NewChannel w3_x0 (migrate_AtChat_Id_Id w3_x1) w3_x2 w3_x3

        Evergreen.V65.AtChat.Protocol.Local_EditChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Local_EditChannel
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                w3_x2
                w3_x3

        Evergreen.V65.AtChat.Protocol.Local_DeleteChannel w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_DeleteChannel (migrate_AtChat_Id_Id w3_x0) (migrate_AtChat_Id_Id w3_x1)

        Evergreen.V65.AtChat.Protocol.Local_EditGuildName w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_EditGuildName (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Local_DeleteGuild w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_DeleteGuild (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V65.AtChat.Protocol.Local_LeaveGuild w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_LeaveGuild (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V65.AtChat.Protocol.Local_NewInviteLink w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_NewInviteLink
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_SecretId_SecretId w3_x2)

        Evergreen.V65.AtChat.Protocol.Local_DeleteInviteLink w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_DeleteInviteLink
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_SecretId_SecretId w3_x1)

        Evergreen.V65.AtChat.Protocol.Local_BanMember w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_BanMember (migrate_AtChat_Id_Id w3_x0) (migrate_AtChat_Id_Id w3_x1)

        Evergreen.V65.AtChat.Protocol.Local_NewGuild w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_NewGuild
                w3_x0
                w3_x1
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_Id_Id w3_x2)

        Evergreen.V65.AtChat.Protocol.Local_MemberTyping w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_MemberTyping w3_x0 w3_x1

        Evergreen.V65.AtChat.Protocol.Local_AddReactionEmoji w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_AddReactionEmoji w3_x0 w3_x1 w3_x2

        Evergreen.V65.AtChat.Protocol.Local_RemoveReactionEmoji w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_RemoveReactionEmoji w3_x0 w3_x1 w3_x2

        Evergreen.V65.AtChat.Protocol.Local_SendEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V74.AtChat.Protocol.Local_SendEditMessage
                w3_x0
                w3_x1
                w3_x2
                w3_x3
                w3_x4
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x5)
                    )
                )

        Evergreen.V65.AtChat.Protocol.Local_Discord_SendEditGuildMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V74.AtChat.Protocol.Local_Discord_SendEditGuildMessage
                w3_x0
                w3_x1
                (migrate_AtChat_Discord_Id w3_x2)
                (migrate_AtChat_Discord_Id w3_x3)
                (migrate_AtChat_Discord_Id w3_x4)
                w3_x5
                w3_x6

        Evergreen.V65.AtChat.Protocol.Local_Discord_SendEditDmMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V74.AtChat.Protocol.Local_Discord_SendEditDmMessage
                w3_x0
                w3_x1
                w3_x2
                (migrate_AtChat_Id_Id w3_x3)
                w3_x4

        Evergreen.V65.AtChat.Protocol.Local_MemberEditTyping w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_MemberEditTyping w3_x0 w3_x1 w3_x2

        Evergreen.V65.AtChat.Protocol.Local_SetLastViewed w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_SetLastViewed w3_x0 w3_x1

        Evergreen.V65.AtChat.Protocol.Local_DeleteMessage w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_DeleteMessage w3_x0 w3_x1

        Evergreen.V65.AtChat.Protocol.Local_CurrentlyViewing w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_CurrentlyViewing w3_x0 w3_x1

        Evergreen.V65.AtChat.Protocol.Local_SetName w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_SetName w3_x0

        Evergreen.V65.AtChat.Protocol.Local_LoadChannelMessages w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_LoadChannelMessages
                w3_x0
                (migrate_AtChat_VisibleMessages_PageRequest w3_x1)
                w3_x2

        Evergreen.V65.AtChat.Protocol.Local_LoadThreadMessages w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Local_LoadThreadMessages
                w3_x0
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

        Evergreen.V65.AtChat.Protocol.Local_Slack_LoadChannelMessages w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_Slack_LoadChannelMessages
                w3_x0
                (migrate_AtChat_VisibleMessages_PageRequest w3_x1)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message
                                        migrate_AtChat_Slack_Id
                                        migrate_AtChat_Slack_Id
                                        w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x2
                )

        Evergreen.V65.AtChat.Protocol.Local_Slack_LoadThreadMessages w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Local_Slack_LoadThreadMessages
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_VisibleMessages_PageRequest w3_x2)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message
                                        migrate_AtChat_Slack_Id
                                        migrate_AtChat_Slack_Id
                                        w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x3
                )

        Evergreen.V65.AtChat.Protocol.Local_Discord_LoadChannelMessages w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_Discord_LoadChannelMessages
                w3_x0
                (migrate_AtChat_VisibleMessages_PageRequest w3_x1)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message
                                        migrate_AtChat_Discord_Id
                                        migrate_AtChat_Discord_Id
                                        w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x2
                )

        Evergreen.V65.AtChat.Protocol.Local_Discord_LoadThreadMessages w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Local_Discord_LoadThreadMessages
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_VisibleMessages_PageRequest w3_x2)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k
                                    , migrate_AtChat_Message_Message
                                        migrate_AtChat_Discord_Id
                                        migrate_AtChat_Discord_Id
                                        w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x3
                )

        Evergreen.V65.AtChat.Protocol.Local_SetGuildNotificationLevel w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_SetGuildNotificationLevel (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Local_SetDiscordGuildNotificationLevel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_SetDiscordGuildNotificationLevel
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                w3_x2

        Evergreen.V65.AtChat.Protocol.Local_SetSlackWorkspaceNotificationLevel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_SetSlackWorkspaceNotificationLevel
                (migrate_AtChat_Slack_Id w3_x0)
                (migrate_AtChat_Slack_Id w3_x1)
                w3_x2

        Evergreen.V65.AtChat.Protocol.Local_SetNotificationMode w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_SetNotificationMode w3_x0

        Evergreen.V65.AtChat.Protocol.Local_ExpandUserOptionSection w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_ExpandUserOptionSection w3_x0 w3_x1

        Evergreen.V65.AtChat.Protocol.Local_CollapseUserOptionSection w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_CollapseUserOptionSection w3_x0

        Evergreen.V65.AtChat.Protocol.Local_SetSheepGameQuestions w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_SetSheepGameQuestions (migrate_AtChat_IdArray_IdArray identity w3_x0)

        Evergreen.V65.AtChat.Protocol.Local_SetEmailNotifications w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_SetEmailNotifications w3_x0

        Evergreen.V65.AtChat.Protocol.Local_SetEmbedVisibility w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_SetEmbedVisibility w3_x0

        Evergreen.V65.AtChat.Protocol.Local_SetDeletedMessageVisibility w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_SetDeletedMessageVisibility w3_x0

        Evergreen.V65.AtChat.Protocol.Local_ScheduleAccountDeletion w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_ScheduleAccountDeletion w3_x0

        Evergreen.V65.AtChat.Protocol.Local_CancelAccountDeletion ->
            Evergreen.V74.AtChat.Protocol.Local_CancelAccountDeletion

        Evergreen.V65.AtChat.Protocol.Local_RegisterPushSubscription w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_RegisterPushSubscription w3_x0 w3_x1

        Evergreen.V65.AtChat.Protocol.Local_TextEditor w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_TextEditor w3_x0

        Evergreen.V65.AtChat.Protocol.Local_UnlinkDiscordUser w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_UnlinkDiscordUser (migrate_AtChat_Discord_Id w3_x0)

        Evergreen.V65.AtChat.Protocol.Local_StartReloadingDiscordUser w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_StartReloadingDiscordUser w3_x0 (migrate_AtChat_Discord_Id w3_x1)

        Evergreen.V65.AtChat.Protocol.Local_LinkDiscordAcknowledgementIsChecked w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_LinkDiscordAcknowledgementIsChecked w3_x0

        Evergreen.V65.AtChat.Protocol.Local_LinkSlackAcknowledgementIsChecked w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_LinkSlackAcknowledgementIsChecked w3_x0

        Evergreen.V65.AtChat.Protocol.Local_SetDomainWhitelist w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_SetDomainWhitelist w3_x0 w3_x1

        Evergreen.V65.AtChat.Protocol.Local_SetEmojiSkinTone w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_SetEmojiSkinTone w3_x0

        Evergreen.V65.AtChat.Protocol.Local_SetUserColor w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_SetUserColor w3_x0

        Evergreen.V65.AtChat.Protocol.Local_AddCustomEmojisAndStickersToUser w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_AddCustomEmojisAndStickersToUser
                (SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList w3_x0)))
                (SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList w3_x1)))

        Evergreen.V65.AtChat.Protocol.Local_VoiceChatChange w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_VoiceChatChange w3_x0

        Evergreen.V65.AtChat.Protocol.Local_Game w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_Game w3_x0 w3_x1

        Evergreen.V65.AtChat.Protocol.Local_Drawing w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_Drawing w3_x0 w3_x1 w3_x2

        Evergreen.V65.AtChat.Protocol.Local_SetMuteChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_SetMuteChannel
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                w3_x2

        Evergreen.V65.AtChat.Protocol.Local_SetMuteThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Local_SetMuteThread
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Id_Id w3_x2)
                w3_x3

        Evergreen.V65.AtChat.Protocol.Local_SetMuteDiscordChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Local_SetMuteDiscordChannel
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_Discord_Id w3_x2)
                w3_x3

        Evergreen.V65.AtChat.Protocol.Local_SetMuteDiscordThread w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V74.AtChat.Protocol.Local_SetMuteDiscordThread
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_Discord_Id w3_x2)
                (migrate_AtChat_Id_Id w3_x3)
                w3_x4

        Evergreen.V65.AtChat.Protocol.Local_SetMuteGuild w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_SetMuteGuild (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Local_SetMuteDiscordGuild w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_SetMuteDiscordGuild
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                w3_x2

        Evergreen.V65.AtChat.Protocol.Local_SetMuteSlackWorkspace w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_SetMuteSlackWorkspace
                (migrate_AtChat_Slack_Id w3_x0)
                (migrate_AtChat_Slack_Id w3_x1)
                w3_x2

        Evergreen.V65.AtChat.Protocol.Local_SetMuteSlackChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Local_SetMuteSlackChannel
                (migrate_AtChat_Slack_Id w3_x0)
                (migrate_AtChat_Slack_Id w3_x1)
                (migrate_AtChat_Slack_Id w3_x2)
                w3_x3

        Evergreen.V65.AtChat.Protocol.Local_SetMuteSlackThread w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V74.AtChat.Protocol.Local_SetMuteSlackThread
                (migrate_AtChat_Slack_Id w3_x0)
                (migrate_AtChat_Slack_Id w3_x1)
                (migrate_AtChat_Slack_Id w3_x2)
                (migrate_AtChat_Id_Id w3_x3)
                w3_x4

        Evergreen.V65.AtChat.Protocol.Local_SetMuteDiscordDm w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_SetMuteDiscordDm
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                w3_x2

        Evergreen.V65.AtChat.Protocol.Local_SetMuteSlackDm w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_SetMuteSlackDm
                (migrate_AtChat_Slack_Id w3_x0)
                (migrate_AtChat_Slack_Id w3_x1)
                w3_x2

        Evergreen.V65.AtChat.Protocol.Local_SetMuteSlackDmThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Local_SetMuteSlackDmThread
                (migrate_AtChat_Slack_Id w3_x0)
                (migrate_AtChat_Slack_Id w3_x1)
                (migrate_AtChat_Id_Id w3_x2)
                w3_x3

        Evergreen.V65.AtChat.Protocol.Local_RequestE2ee w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_RequestE2ee w3_x0

        Evergreen.V65.AtChat.Protocol.Local_DeclineE2eeRequestAsInitiator w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_DeclineE2eeRequestAsInitiator w3_x0

        Evergreen.V65.AtChat.Protocol.Local_DeclineE2eeRequest w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_DeclineE2eeRequest w3_x0

        Evergreen.V65.AtChat.Protocol.Local_SetPublicKey w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_SetPublicKey
                w3_x0
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Protocol_ChannelDataToEncrypt))
                    w3_x1
                )

        Evergreen.V65.AtChat.Protocol.Local_EncryptOldMessages w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_EncryptOldMessages
                w3_x0
                (List.map
                    (\( w3_t2_0, w3_t2_1, w3_t2_2 ) ->
                        ( w3_t2_0, w3_t2_1, migrate_AtChat_Encryption_EncryptedData w3_t2_2 )
                    )
                    w3_x1
                )

        Evergreen.V65.AtChat.Protocol.Local_DisableE2ee w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Local_DisableE2ee
                w3_x0
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_Protocol_ChannelDataToDecrypt w3_x1)

        Evergreen.V65.AtChat.Protocol.Local_DecryptOldMessages w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_DecryptOldMessages
                w3_x0
                w3_x1
                (List.map
                    (\( w3_t2_0, w3_t2_1 ) ->
                        ( w3_t2_0
                        , migrate_AtChat_Message_MessageContent migrate_AtChat_Id_Id migrate_AtChat_Id_Id w3_t2_1
                        )
                    )
                    w3_x2
                )

        Evergreen.V65.AtChat.Protocol.Local_SetE2eeRisksAccepted w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_SetE2eeRisksAccepted w3_x0

        Evergreen.V65.AtChat.Protocol.Local_SetGuildOrder w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Local_SetGuildOrder w3_x0

        Evergreen.V65.AtChat.Protocol.Local_AcceptE2ee w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Local_AcceptE2ee
                w3_x0
                w3_x1
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Protocol_ChannelDataToEncrypt))
                    w3_x2
                )

        Evergreen.V65.AtChat.Protocol.Local_SendEncryptedMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V74.AtChat.Protocol.Local_SendEncryptedMessage
                w3_x0
                w3_x1
                w3_x2
                (migrate_AtChat_Encryption_EncryptedData w3_x3)
                w3_x4
                w3_x5

        Evergreen.V65.AtChat.Protocol.Local_SendEncryptedEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V74.AtChat.Protocol.Local_SendEncryptedEditMessage
                w3_x0
                w3_x1
                w3_x2
                w3_x3
                (migrate_AtChat_Encryption_EncryptedData w3_x4)


migrate_AtChat_Protocol_ServerChange :
    Evergreen.V65.AtChat.Protocol.ServerChange
    -> Evergreen.V74.AtChat.Protocol.ServerChange
migrate_AtChat_Protocol_ServerChange old =
    case old of
        Evergreen.V65.AtChat.Protocol.Server_SendMessage w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_SendMessage
                ((\w3_r1 ->
                    { senderId = migrate_AtChat_Id_Id w3_r1.senderId
                    , sender = w3_r1.sender
                    , sentAt = w3_r1.sentAt
                    , guildOrDmId = w3_r1.guildOrDmId
                    , content =
                        migrate_Nonempty_Nonempty
                            (migrate_AtChat_RichText_RichText migrate_AtChat_Id_Id migrate_AtChat_Id_Id)
                            w3_r1.content
                    , threadRoute = w3_r1.threadRoute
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

        Evergreen.V65.AtChat.Protocol.Server_Slack_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V74.AtChat.Protocol.Server_Slack_SendMessage
                w3_x0
                w3_x1
                w3_x2
                (migrate_Nonempty_Nonempty
                    (migrate_AtChat_RichText_RichText migrate_AtChat_Slack_Id migrate_AtChat_Slack_Id)
                    w3_x3
                )
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x4)
                    )
                )
                (Maybe.map (migrate_AtChat_Message_Message migrate_AtChat_Slack_Id migrate_AtChat_Slack_Id) w3_x5)

        Evergreen.V65.AtChat.Protocol.Server_Slack_EditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V74.AtChat.Protocol.Server_Slack_EditMessage
                w3_x0
                (migrate_AtChat_Slack_Id w3_x1)
                w3_x2
                w3_x3
                (migrate_Nonempty_Nonempty
                    (migrate_AtChat_RichText_RichText migrate_AtChat_Slack_Id migrate_AtChat_Slack_Id)
                    w3_x4
                )

        Evergreen.V65.AtChat.Protocol.Server_Slack_DeleteMessage w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_Slack_DeleteMessage w3_x0 w3_x1

        Evergreen.V65.AtChat.Protocol.Server_Slack_UnlinkUser w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_Slack_UnlinkUser (migrate_AtChat_Slack_Id w3_x0)

        Evergreen.V65.AtChat.Protocol.Server_Slack_UserLoaded w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_Slack_UserLoaded (migrate_AtChat_Slack_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Server_Slack_WorkspaceRenamed w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_Slack_WorkspaceRenamed (migrate_AtChat_Slack_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Server_Slack_ChannelRenamed w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_Slack_ChannelRenamed
                (migrate_AtChat_Slack_Id w3_x0)
                (migrate_AtChat_Slack_Id w3_x1)
                w3_x2

        Evergreen.V65.AtChat.Protocol.Server_Slack_NeedsAuthAgain w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_Slack_NeedsAuthAgain (migrate_AtChat_Slack_Id w3_x0)

        Evergreen.V65.AtChat.Protocol.Server_Slack_GotMessageEmbed w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_Slack_GotMessageEmbed w3_x0 w3_x1 w3_x2

        Evergreen.V65.AtChat.Protocol.Server_Slack_LinkedUserLoaded w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_Slack_LinkedUserLoaded
                (migrate_AtChat_Slack_Id w3_x0)
                (migrate_AtChat_Slack_Id w3_x1)
                ((\w3_r1 ->
                    { workspaces =
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Slack_Id w3_p2_k
                                    , migrate_AtChat_LocalState_SlackFrontendWorkspace w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_r1.workspaces)
                            )
                    , dmChannels =
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Slack_Id w3_p2_k
                                    , migrate_AtChat_LocalState_SlackFrontendDmChannel w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_r1.dmChannels)
                            )
                    , users =
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) -> ( migrate_AtChat_Slack_Id w3_p2_k, w3_p2_v ))
                                (SeqDict.toList w3_r1.users)
                            )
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

        Evergreen.V65.AtChat.Protocol.Server_Slack_CustomEmojisLoaded w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_Slack_CustomEmojisLoaded
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x0)
                    )
                )

        Evergreen.V65.AtChat.Protocol.Server_Slack_CustomEmojiAdded w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_Slack_CustomEmojiAdded
                (migrate_AtChat_Slack_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                w3_x2

        Evergreen.V65.AtChat.Protocol.Server_Slack_AddReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_Slack_AddReactionEmoji
                (migrate_AtChat_Slack_Id w3_x0)
                w3_x1
                w3_x2
                w3_x3

        Evergreen.V65.AtChat.Protocol.Server_Slack_RemoveReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_Slack_RemoveReactionEmoji
                (migrate_AtChat_Slack_Id w3_x0)
                w3_x1
                w3_x2
                w3_x3

        Evergreen.V65.AtChat.Protocol.Server_Discord_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V74.AtChat.Protocol.Server_Discord_SendMessage
                w3_x0
                w3_x1
                w3_x2
                (migrate_Nonempty_Nonempty
                    (migrate_AtChat_RichText_RichText migrate_AtChat_Discord_Id migrate_AtChat_Discord_Id)
                    w3_x3
                )
                w3_x4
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

        Evergreen.V65.AtChat.Protocol.Server_NewChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_NewChannel w3_x0 (migrate_AtChat_Id_Id w3_x1) w3_x2 w3_x3

        Evergreen.V65.AtChat.Protocol.Server_ImportedChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_ImportedChannel
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_LocalState_FrontendChannel w3_x2)

        Evergreen.V65.AtChat.Protocol.Server_EditChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_EditChannel
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                w3_x2
                w3_x3

        Evergreen.V65.AtChat.Protocol.Server_DeleteChannel w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_DeleteChannel (migrate_AtChat_Id_Id w3_x0) (migrate_AtChat_Id_Id w3_x1)

        Evergreen.V65.AtChat.Protocol.Server_EditGuildName w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_EditGuildName (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Server_DeleteGuild w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_DeleteGuild (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V65.AtChat.Protocol.Server_NewInviteLink w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_NewInviteLink
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Id_Id w3_x2)
                (migrate_AtChat_SecretId_SecretId w3_x3)

        Evergreen.V65.AtChat.Protocol.Server_DeleteInviteLink w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_DeleteInviteLink
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_SecretId_SecretId w3_x1)

        Evergreen.V65.AtChat.Protocol.Server_MemberJoined w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_MemberJoined
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Id_Id w3_x2)
                w3_x3

        Evergreen.V65.AtChat.Protocol.Server_MemberLeft w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_MemberLeft (migrate_AtChat_Id_Id w3_x0) (migrate_AtChat_Id_Id w3_x1)

        Evergreen.V65.AtChat.Protocol.Server_YouJoinedGuildByInvite w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_YouJoinedGuildByInvite
                (Result.mapError
                    migrate_AtChat_LocalState_JoinGuildError
                    (Result.map
                        (\w3_r2 ->
                            { guildId = migrate_AtChat_Id_Id w3_r2.guildId
                            , guild = migrate_AtChat_LocalState_FrontendGuild w3_r2.guild
                            , owner = w3_r2.owner
                            , members =
                                SeqDict.fromList
                                    (List.map
                                        (\( w3_p3_k, w3_p3_v ) -> ( migrate_AtChat_Id_Id w3_p3_k, w3_p3_v ))
                                        (SeqDict.toList w3_r2.members)
                                    )
                            }
                        )
                        w3_x0
                    )
                )

        Evergreen.V65.AtChat.Protocol.Server_MemberTyping w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_MemberTyping w3_x0 (migrate_AtChat_Id_Id w3_x1) w3_x2 w3_x3

        Evergreen.V65.AtChat.Protocol.Server_DiscordGuildMemberTyping w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordGuildMemberTyping
                w3_x0
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_Discord_Id w3_x2)
                (migrate_AtChat_Discord_Id w3_x3)
                w3_x4

        Evergreen.V65.AtChat.Protocol.Server_DiscordDmMemberTyping w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordDmMemberTyping
                w3_x0
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_Discord_Id w3_x2)

        Evergreen.V65.AtChat.Protocol.Server_AddReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_AddReactionEmoji (migrate_AtChat_Id_Id w3_x0) w3_x1 w3_x2 w3_x3

        Evergreen.V65.AtChat.Protocol.Server_CallRecordingStarted w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_CallRecordingStarted
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                w3_x2
                (migrate_NonemptySet_NonemptySet migrate_AtChat_Id_Id w3_x3)

        Evergreen.V65.AtChat.Protocol.Server_CallRecordingUploadProgress w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_CallRecordingUploadProgress
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Message_CallRecordingFile migrate_AtChat_Id_Id w3_x2)

        Evergreen.V65.AtChat.Protocol.Server_CallRecordingUploadFinished w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_CallRecordingUploadFinished
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Id_Id w3_x2)

        Evergreen.V65.AtChat.Protocol.Server_CallRecordingZipBuilt w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_CallRecordingZipBuilt w3_x0 (migrate_AtChat_Id_Id w3_x1) w3_x2

        Evergreen.V65.AtChat.Protocol.Server_RemoveReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_RemoveReactionEmoji (migrate_AtChat_Id_Id w3_x0) w3_x1 w3_x2 w3_x3

        Evergreen.V65.AtChat.Protocol.Server_DiscordAddReactionGuildEmoji w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordAddReactionGuildEmoji
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_Discord_Id w3_x2)
                w3_x3
                w3_x4

        Evergreen.V65.AtChat.Protocol.Server_DiscordAddReactionDmEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordAddReactionDmEmoji
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_Id_Id w3_x2)
                w3_x3

        Evergreen.V65.AtChat.Protocol.Server_DiscordRemoveReactionGuildEmoji w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordRemoveReactionGuildEmoji
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_Discord_Id w3_x2)
                w3_x3
                w3_x4

        Evergreen.V65.AtChat.Protocol.Server_DiscordRemoveReactionDmEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordRemoveReactionDmEmoji
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_Id_Id w3_x2)
                w3_x3

        Evergreen.V65.AtChat.Protocol.Server_SendEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V74.AtChat.Protocol.Server_SendEditMessage
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                w3_x2
                w3_x3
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

        Evergreen.V65.AtChat.Protocol.Server_DiscordSendEditGuildMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordSendEditGuildMessage
                w3_x0
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_Discord_Id w3_x2)
                (migrate_AtChat_Discord_Id w3_x3)
                w3_x4
                (migrate_Nonempty_Nonempty
                    (migrate_AtChat_RichText_RichText migrate_AtChat_Discord_Id migrate_AtChat_Discord_Id)
                    w3_x5
                )
                w3_x6

        Evergreen.V65.AtChat.Protocol.Server_DiscordSendEditDmMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordSendEditDmMessage
                w3_x0
                w3_x1
                (migrate_AtChat_Id_Id w3_x2)
                (migrate_Nonempty_Nonempty
                    (migrate_AtChat_RichText_RichText migrate_AtChat_Discord_Id migrate_AtChat_Discord_Id)
                    w3_x3
                )
                w3_x4

        Evergreen.V65.AtChat.Protocol.Server_MemberEditTyping w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_MemberEditTyping w3_x0 (migrate_AtChat_Id_Id w3_x1) w3_x2 w3_x3

        Evergreen.V65.AtChat.Protocol.Server_DeleteMessage w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_DeleteMessage w3_x0 w3_x1

        Evergreen.V65.AtChat.Protocol.Server_DiscordDeleteGuildMessage w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordDeleteGuildMessage
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                w3_x2

        Evergreen.V65.AtChat.Protocol.Server_DiscordForumPostDeleted w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordForumPostDeleted
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_Id_Id w3_x2)

        Evergreen.V65.AtChat.Protocol.Server_DiscordDeleteDmMessage w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordDeleteDmMessage
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)

        Evergreen.V65.AtChat.Protocol.Server_SetName w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_SetName (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Server_SetUserColor w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_SetUserColor (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Server_SetUserIcon w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_SetUserIcon (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Server_SetGuildIcon w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_SetGuildIcon (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Server_PushNotificationsReset w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_PushNotificationsReset w3_x0

        Evergreen.V65.AtChat.Protocol.Server_SetGuildNotificationLevel w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_SetGuildNotificationLevel (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Server_SetDiscordGuildNotificationLevel w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_SetDiscordGuildNotificationLevel
                (migrate_AtChat_Discord_Id w3_x0)
                w3_x1

        Evergreen.V65.AtChat.Protocol.Server_SetSlackWorkspaceNotificationLevel w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_SetSlackWorkspaceNotificationLevel
                (migrate_AtChat_Slack_Id w3_x0)
                w3_x1

        Evergreen.V65.AtChat.Protocol.Server_PushNotificationFailed w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_PushNotificationFailed w3_x0 w3_x1

        Evergreen.V65.AtChat.Protocol.Server_NewSession w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_NewSession w3_x0 w3_x1

        Evergreen.V65.AtChat.Protocol.Server_LoggedOut w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_LoggedOut w3_x0

        Evergreen.V65.AtChat.Protocol.Server_CurrentlyViewing w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_CurrentlyViewing w3_x0 w3_x1 w3_x2

        Evergreen.V65.AtChat.Protocol.Server_ClientDisconnected w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_ClientDisconnected w3_x0 w3_x1 w3_x2

        Evergreen.V65.AtChat.Protocol.Server_TextEditor w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_TextEditor w3_x0

        Evergreen.V65.AtChat.Protocol.Server_LinkDiscordUser w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_LinkDiscordUser (migrate_AtChat_Discord_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Server_UnlinkDiscordUser w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_UnlinkDiscordUser (migrate_AtChat_Discord_Id w3_x0)

        Evergreen.V65.AtChat.Protocol.Server_DiscordChannelCreated w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 w3_x7 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordChannelCreated
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                w3_x2
                w3_x3
                w3_x4
                w3_x5
                w3_x6
                (Maybe.map migrate_AtChat_Discord_Id w3_x7)

        Evergreen.V65.AtChat.Protocol.Server_DiscordDmChannelCreated w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordDmChannelCreated
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_NonemptyDict_NonemptyDict migrate_AtChat_Discord_Id identity w3_x1)

        Evergreen.V65.AtChat.Protocol.Server_DiscordDmChannelRecipientRemoved w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordDmChannelRecipientRemoved
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)

        Evergreen.V65.AtChat.Protocol.Server_DiscordNeedsAuthAgain w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordNeedsAuthAgain (migrate_AtChat_Discord_Id w3_x0)

        Evergreen.V65.AtChat.Protocol.Server_DiscordUserLoadingDataIsDone w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordUserLoadingDataIsDone
                (migrate_AtChat_Discord_Id w3_x0)
                (Result.mapError
                    identity
                    (Result.map
                        (\w3_r2 ->
                            { discordGuilds =
                                SeqDict.fromList
                                    (List.map
                                        (\( w3_p3_k, w3_p3_v ) ->
                                            ( migrate_AtChat_Discord_Id w3_p3_k
                                            , migrate_AtChat_LocalState_DiscordFrontendGuild w3_p3_v
                                            )
                                        )
                                        (SeqDict.toList w3_r2.discordGuilds)
                                    )
                            , discordDms =
                                SeqDict.fromList
                                    (List.map
                                        (\( w3_p3_k, w3_p3_v ) -> ( migrate_AtChat_Discord_Id w3_p3_k, w3_p3_v ))
                                        (SeqDict.toList w3_r2.discordDms)
                                    )
                            , discordUsers =
                                SeqDict.fromList
                                    (List.map
                                        (\( w3_p3_k, w3_p3_v ) -> ( migrate_AtChat_Discord_Id w3_p3_k, w3_p3_v ))
                                        (SeqDict.toList w3_r2.discordUsers)
                                    )
                            , markEverythingAsViewed = w3_r2.markEverythingAsViewed
                            }
                        )
                        w3_x1
                    )
                )

        Evergreen.V65.AtChat.Protocol.Server_StartReloadingDiscordUser w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_StartReloadingDiscordUser w3_x0 (migrate_AtChat_Discord_Id w3_x1)

        Evergreen.V65.AtChat.Protocol.Server_LoadingDiscordChannelChanged w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_LoadingDiscordChannelChanged
                (migrate_AtChat_Discord_Id w3_x0)
                (Maybe.map (migrate_AtChat_LocalState_LoadingDiscordChannel identity) w3_x1)

        Evergreen.V65.AtChat.Protocol.Server_LoadAdminData w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_LoadAdminData (migrate_AtChat_Pages_Admin_InitAdminData w3_x0)

        Evergreen.V65.AtChat.Protocol.Server_NewLog w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_NewLog w3_x0 w3_x1

        Evergreen.V65.AtChat.Protocol.Server_BackupGenerated w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_BackupGenerated (migrate_AtChat_LocalState_LastBackup w3_x0)

        Evergreen.V65.AtChat.Protocol.Server_GotGuildMessageEmbed w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_GotGuildMessageEmbed
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                w3_x2
                w3_x3

        Evergreen.V65.AtChat.Protocol.Server_GotDmMessageEmbed w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_GotDmMessageEmbed (migrate_AtChat_Id_Id w3_x0) w3_x1 w3_x2

        Evergreen.V65.AtChat.Protocol.Server_GotDiscordGuildMessageEmbed w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_GotDiscordGuildMessageEmbed
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                w3_x2
                w3_x3

        Evergreen.V65.AtChat.Protocol.Server_GotDiscordDmMessageEmbed w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_GotDiscordDmMessageEmbed
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                w3_x2

        Evergreen.V65.AtChat.Protocol.Server_DiscordGuildJoinedOrCreated w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordGuildJoinedOrCreated
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_LocalState_DiscordFrontendGuild w3_x2)

        Evergreen.V65.AtChat.Protocol.Server_DiscordGuildLeftOrDeleted w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordGuildLeftOrDeleted
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)

        Evergreen.V65.AtChat.Protocol.Server_DiscordUpdateChannel w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordUpdateChannel
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                w3_x2
                w3_x3
                w3_x4
                w3_x5
                (Maybe.map migrate_AtChat_Discord_Id w3_x6)

        Evergreen.V65.AtChat.Protocol.Server_DiscordChannelDeleted w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordChannelDeleted
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)

        Evergreen.V65.AtChat.Protocol.Server_DiscordUpdateCategory w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordUpdateCategory
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_LocalState_DiscordCategory w3_x2)

        Evergreen.V65.AtChat.Protocol.Server_DiscordCategoryDeleted w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordCategoryDeleted
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)

        Evergreen.V65.AtChat.Protocol.Server_DiscordUpdateGuild w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordUpdateGuild
                (migrate_AtChat_Discord_Id w3_x0)
                w3_x1
                w3_x2
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) ->
                            ( migrate_AtChat_Discord_Id w3_p1_k, migrate_AtChat_LocalState_DiscordRole w3_p1_v )
                        )
                        (SeqDict.toList w3_x3)
                    )
                )

        Evergreen.V65.AtChat.Protocol.Server_DiscordUpdateRole w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordUpdateRole
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_LocalState_DiscordRole w3_x2)

        Evergreen.V65.AtChat.Protocol.Server_DiscordUpdateGuildCustomEmojis w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordUpdateGuildCustomEmojis
                (migrate_AtChat_Discord_Id w3_x0)
                (SeqSet.fromList (List.map migrate_AtChat_Id_Id (SeqSet.toList w3_x1)))

        Evergreen.V65.AtChat.Protocol.Server_UpdateDiscordMembers w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_UpdateDiscordMembers
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_MembersAndOwner_MembersAndOwner
                    migrate_AtChat_Discord_Id
                    (\w3_r2 ->
                        { joinedAt = w3_r2.joinedAt
                        , roles = SeqSet.fromList (List.map migrate_AtChat_Discord_Id (SeqSet.toList w3_r2.roles))
                        }
                    )
                    w3_x1
                )

        Evergreen.V65.AtChat.Protocol.Server_DiscordGuildMemberJoined w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordGuildMemberJoined
                w3_x0
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_Discord_Id w3_x2)
                (migrate_AtChat_Discord_Id w3_x3)
                w3_x4
                w3_x5

        Evergreen.V65.AtChat.Protocol.Server_LinkedDiscordUserStickersLoaded w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_LinkedDiscordUserStickersLoaded
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x0)
                    )
                )

        Evergreen.V65.AtChat.Protocol.Server_LinkedDiscordUserCustomEmojisLoaded w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_LinkedDiscordUserCustomEmojisLoaded
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v ))
                        (SeqDict.toList w3_x0)
                    )
                )

        Evergreen.V65.AtChat.Protocol.Server_VoiceChatChange w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_VoiceChatChange w3_x0

        Evergreen.V65.AtChat.Protocol.Server_Game w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_Game (migrate_AtChat_Id_Id w3_x0) w3_x1 w3_x2

        Evergreen.V65.AtChat.Protocol.Server_Drawing w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_Drawing (migrate_AtChat_Id_Id w3_x0) w3_x1 w3_x2 w3_x3

        Evergreen.V65.AtChat.Protocol.Server_SetMuteChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_SetMuteChannel
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                w3_x2

        Evergreen.V65.AtChat.Protocol.Server_SetMuteThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_SetMuteThread
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                (migrate_AtChat_Id_Id w3_x2)
                w3_x3

        Evergreen.V65.AtChat.Protocol.Server_SetMuteDiscordChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_SetMuteDiscordChannel
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                w3_x2

        Evergreen.V65.AtChat.Protocol.Server_SetMuteDiscordThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_SetMuteDiscordThread
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_Id_Id w3_x2)
                w3_x3

        Evergreen.V65.AtChat.Protocol.Server_SetMuteGuild w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_SetMuteGuild (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Server_SetGuildOrder w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_SetGuildOrder w3_x0

        Evergreen.V65.AtChat.Protocol.Server_SetMuteDiscordGuild w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_SetMuteDiscordGuild (migrate_AtChat_Discord_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Server_SetMuteSlackWorkspace w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_SetMuteSlackWorkspace (migrate_AtChat_Slack_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Server_SetMuteSlackChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_SetMuteSlackChannel
                (migrate_AtChat_Slack_Id w3_x0)
                (migrate_AtChat_Slack_Id w3_x1)
                w3_x2

        Evergreen.V65.AtChat.Protocol.Server_SetMuteSlackThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Protocol.Server_SetMuteSlackThread
                (migrate_AtChat_Slack_Id w3_x0)
                (migrate_AtChat_Slack_Id w3_x1)
                (migrate_AtChat_Id_Id w3_x2)
                w3_x3

        Evergreen.V65.AtChat.Protocol.Server_SetMuteDiscordDm w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_SetMuteDiscordDm (migrate_AtChat_Discord_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Server_SetMuteSlackDm w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_SetMuteSlackDm (migrate_AtChat_Slack_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Server_SetMuteSlackDmThread w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_SetMuteSlackDmThread
                (migrate_AtChat_Slack_Id w3_x0)
                (migrate_AtChat_Id_Id w3_x1)
                w3_x2

        Evergreen.V65.AtChat.Protocol.Server_DiscordAvatarsLoaded w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_DiscordAvatarsLoaded (migrate_AtChat_Discord_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Server_E2eeRequested w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_E2eeRequested
                w3_x0
                ((\( w3_t1_0, w3_t1_1 ) -> ( migrate_AtChat_Id_Id w3_t1_0, w3_t1_1 )) w3_x1)

        Evergreen.V65.AtChat.Protocol.Server_E2eeRequestCancelled w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_E2eeRequestCancelled w3_x0

        Evergreen.V65.AtChat.Protocol.Server_E2eeRequestDeclined w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_E2eeRequestDeclined w3_x0 (migrate_AtChat_Id_Id w3_x1)

        Evergreen.V65.AtChat.Protocol.Server_E2eeAccepted w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_E2eeAccepted w3_x0 w3_x1

        Evergreen.V65.AtChat.Protocol.Server_SetPublicKey w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Protocol.Server_SetPublicKey (migrate_AtChat_Id_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.Protocol.Server_SendEncryptedMessage w3_x0 ->
            Evergreen.V74.AtChat.Protocol.Server_SendEncryptedMessage
                ((\w3_r1 ->
                    { senderId = migrate_AtChat_Id_Id w3_r1.senderId
                    , sender = w3_r1.sender
                    , sentAt = w3_r1.sentAt
                    , id = w3_r1.id
                    , content = migrate_AtChat_Encryption_EncryptedData w3_r1.content
                    , threadRoute = w3_r1.threadRoute
                    , fileHashes = w3_r1.fileHashes
                    , repliedToData = migrate_AtChat_Protocol_RepliedToData w3_r1.repliedToData
                    }
                 )
                    w3_x0
                )

        Evergreen.V65.AtChat.Protocol.Server_SendEncryptedEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V74.AtChat.Protocol.Server_SendEncryptedEditMessage
                w3_x0
                (migrate_AtChat_Id_Id w3_x1)
                w3_x2
                w3_x3
                w3_x4
                (migrate_AtChat_Encryption_EncryptedData w3_x5)

        Evergreen.V65.AtChat.Protocol.Server_DisableE2ee w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Protocol.Server_DisableE2ee w3_x0 (migrate_AtChat_Id_Id w3_x1) w3_x2


migrate_AtChat_UploadState : Evergreen.V71.AtChat.UploadState -> Evergreen.V74.AtChat.UploadState
migrate_AtChat_UploadState old =
    case old of
        Evergreen.V71.AtChat.Encrypting ->
            Evergreen.V74.AtChat.Encrypting

        Evergreen.V71.AtChat.Uploading ->
            Evergreen.V74.AtChat.Uploading

        Evergreen.V71.AtChat.Uploaded w3_x0 ->
            Evergreen.V74.AtChat.Uploaded w3_x0

        Evergreen.V71.AtChat.UploadFailed w3_x0 ->
            Evergreen.V74.AtChat.UploadFailed w3_x0


migrate_AtChat_LocalState_AdminData :
    Evergreen.V65.AtChat.LocalState.AdminData
    -> Evergreen.V74.AtChat.LocalState.AdminData
migrate_AtChat_LocalState_AdminData old =
    { users =
        migrate_AtChat_LocalState_AdminDataStatus
            (migrate_NonemptyDict_NonemptyDict migrate_AtChat_Id_Id identity)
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
            (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DmChannel))
            old.dmChannels
    , discordDmChannels =
        migrate_AtChat_LocalState_AdminDataStatus
            (\w3_e1 ->
                SeqDict.fromList
                    (List.map
                        (\( w3_p2_k, w3_p2_v ) ->
                            ( migrate_AtChat_Discord_Id w3_p2_k
                            , migrate_AtChat_LocalState_AdminData_DiscordDmChannel w3_p2_v
                            )
                        )
                        (SeqDict.toList w3_e1)
                    )
            )
            old.discordDmChannels
    , discordUsers =
        migrate_AtChat_LocalState_AdminDataStatus
            (\w3_e1 ->
                SeqDict.fromList
                    (List.map
                        (\( w3_p2_k, w3_p2_v ) ->
                            ( migrate_AtChat_Discord_Id w3_p2_k
                            , migrate_AtChat_LocalState_DiscordUserData_ForAdmin w3_p2_v
                            )
                        )
                        (SeqDict.toList w3_e1)
                    )
            )
            old.discordUsers
    , discordGuilds =
        migrate_AtChat_LocalState_AdminDataStatus
            (\w3_e1 ->
                SeqDict.fromList
                    (List.map
                        (\( w3_p2_k, w3_p2_v ) ->
                            ( migrate_AtChat_Discord_Id w3_p2_k
                            , migrate_AtChat_LocalState_AdminData_DiscordGuild w3_p2_v
                            )
                        )
                        (SeqDict.toList w3_e1)
                    )
            )
            old.discordGuilds
    , slackWorkspaces =
        migrate_AtChat_LocalState_AdminDataStatus
            (\w3_e1 ->
                SeqDict.fromList
                    (List.map
                        (\( w3_p2_k, w3_p2_v ) ->
                            ( migrate_AtChat_Slack_Id w3_p2_k
                            , migrate_AtChat_LocalState_AdminData_SlackWorkspace w3_p2_v
                            )
                        )
                        (SeqDict.toList w3_e1)
                    )
            )
            old.slackWorkspaces
    , slackDmChannels =
        migrate_AtChat_LocalState_AdminDataStatus
            (\w3_e1 ->
                SeqDict.fromList
                    (List.map
                        (\( w3_p2_k, w3_p2_v ) ->
                            ( migrate_AtChat_Slack_Id w3_p2_k
                            , migrate_AtChat_LocalState_AdminData_SlackDmChannel w3_p2_v
                            )
                        )
                        (SeqDict.toList w3_e1)
                    )
            )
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
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Discord_Id w3_p1_k
                    , migrate_AtChat_LocalState_LoadingDiscordChannel identity w3_p1_v
                    )
                )
                (SeqDict.toList old.loadingDiscordChannels)
            )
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
    Evergreen.V65.AtChat.LocalState.DiscordCategory
    -> Evergreen.V74.AtChat.LocalState.DiscordCategory
migrate_AtChat_LocalState_DiscordCategory old =
    { name = old.name
    , position = old.position
    }


migrate_AtChat_LocalState_DiscordFrontendChannel :
    Evergreen.V65.AtChat.LocalState.DiscordFrontendChannel
    -> Evergreen.V74.AtChat.LocalState.DiscordFrontendChannel
migrate_AtChat_LocalState_DiscordFrontendChannel old =
    { name = old.name
    , description = old.description
    , isForum = old.isForum
    , messages =
        migrate_AtChat_MessageArray_MessageArray
            migrate_AtChat_Discord_Id
            migrate_AtChat_Discord_Id
            old.messages
    , visibleMessages = migrate_AtChat_VisibleMessages_VisibleMessages old.visibleMessages
    , threads =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v )) (SeqDict.toList old.threads))
    , dateDividerDrawings =
        SeqDict.map
            (\_ -> migrate_AtChat_Drawing_Drawing migrate_AtChat_Discord_Id)
            old.dateDividerDrawings
    , permissionOverwrites = old.permissionOverwrites
    , position = old.position
    , parentId = Maybe.map migrate_AtChat_Discord_Id old.parentId
    }


migrate_AtChat_LocalState_DiscordRole :
    Evergreen.V65.AtChat.LocalState.DiscordRole
    -> Evergreen.V74.AtChat.LocalState.DiscordRole
migrate_AtChat_LocalState_DiscordRole old =
    { name = old.name
    , description = old.description
    , permissions = old.permissions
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


migrate_AtChat_Thread_LastTypedAt :
    (old_channelId -> new_channelId)
    -> Evergreen.V65.AtChat.Thread.LastTypedAt old_channelId
    -> Evergreen.V65.AtChat.Thread.LastTypedAt new_channelId
migrate_AtChat_Thread_LastTypedAt migrate_channelId old =
    { channelId = migrate_channelId old.channelId
    , threadRoute = old.threadRoute
    , time = old.time
    }


migrate_AtChat_LocalState_FrontendChannel :
    Evergreen.V65.AtChat.LocalState.FrontendChannel
    -> Evergreen.V74.AtChat.LocalState.FrontendChannel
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
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v )) (SeqDict.toList old.threads))
    , dateDividerDrawings =
        SeqDict.map
            (\_ -> migrate_AtChat_Drawing_Drawing migrate_AtChat_Id_Id)
            old.dateDividerDrawings
    , games =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v )) (SeqDict.toList old.games))
    }


migrate_AtChat_LocalState_GuildMember :
    Evergreen.V65.AtChat.LocalState.GuildMember
    -> Evergreen.V74.AtChat.LocalState.GuildMember
migrate_AtChat_LocalState_GuildMember old =
    { joinedAt = old.joinedAt
    , lastPostedAt = old.lastPostedAt
    }


migrate_AtChat_SecretId_SecretId :
    Evergreen.V59.AtChat.SecretId.SecretId old_a
    -> Evergreen.V59.AtChat.SecretId.SecretId new_a
migrate_AtChat_SecretId_SecretId old =
    case old of
        Evergreen.V59.AtChat.SecretId.SecretId w3_x0 ->
            Evergreen.V59.AtChat.SecretId.SecretId w3_x0


migrate_AtChat_MessageArray_MessageArray :
    (old_userId -> new_userId)
    -> (old_channelId -> new_channelId)
    -> Evergreen.V65.AtChat.MessageArray.MessageArray old_messageId old_userId old_channelId
    -> Evergreen.V65.AtChat.MessageArray.MessageArray new_messageId new_userId new_channelId
migrate_AtChat_MessageArray_MessageArray migrate_userId migrate_channelId old =
    case old of
        Evergreen.V65.AtChat.MessageArray.MessageArray w3_x0 ->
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
    Evergreen.V65.AtChat.VisibleMessages.VisibleMessages old_messageId
    -> Evergreen.V65.AtChat.VisibleMessages.VisibleMessages new_messageId
migrate_AtChat_VisibleMessages_VisibleMessages old =
    { oldest = migrate_AtChat_Id_Id old.oldest
    , count = old.count
    , loadingMessages = old.loadingMessages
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


migrate_AtChat_LocalState_SlackFrontendChannel :
    Evergreen.V65.AtChat.LocalState.SlackFrontendChannel
    -> Evergreen.V74.AtChat.LocalState.SlackFrontendChannel
migrate_AtChat_LocalState_SlackFrontendChannel old =
    { name = old.name
    , isPrivate = old.isPrivate
    , messages = migrate_AtChat_MessageArray_MessageArray migrate_AtChat_Slack_Id migrate_AtChat_Slack_Id old.messages
    , visibleMessages = migrate_AtChat_VisibleMessages_VisibleMessages old.visibleMessages
    , threads =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, w3_p1_v )) (SeqDict.toList old.threads))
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
    -> Evergreen.V65.AtChat.Message.Message old_messageId old_userId old_channelId
    -> Evergreen.V65.AtChat.Message.Message new_messageId new_userId new_channelId
migrate_AtChat_Message_Message migrate_userId migrate_channelId old =
    case old of
        Evergreen.V65.AtChat.Message.UserTextMessage w3_x0 ->
            Evergreen.V65.AtChat.Message.UserTextMessage
                (migrate_AtChat_Message_UserTextMessageData migrate_userId migrate_channelId w3_x0)

        Evergreen.V65.AtChat.Message.EncryptedUserTextMessage w3_x0 ->
            Evergreen.V65.AtChat.Message.EncryptedUserTextMessage
                (migrate_AtChat_Message_EncryptedUserTextMessageData migrate_userId w3_x0)

        Evergreen.V65.AtChat.Message.UserJoinedMessage w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V65.AtChat.Message.UserJoinedMessage
                w3_x0
                (migrate_userId w3_x1)
                (SeqDict.map (\_ -> migrate_NonemptySet_NonemptySet migrate_userId) w3_x2)
                (migrate_AtChat_Drawing_Drawing migrate_userId w3_x3)

        Evergreen.V65.AtChat.Message.DeletedMessage w3_x0 ->
            Evergreen.V65.AtChat.Message.DeletedMessage w3_x0

        Evergreen.V65.AtChat.Message.CallStarted w3_x0 ->
            Evergreen.V65.AtChat.Message.CallStarted (migrate_AtChat_Message_CallStartedData migrate_userId w3_x0)

        Evergreen.V65.AtChat.Message.GameStarted w3_x0 ->
            Evergreen.V65.AtChat.Message.GameStarted (migrate_AtChat_Message_GameStartedData migrate_userId w3_x0)


migrate_AtChat_Pages_Admin_AdminChange :
    Evergreen.V65.AtChat.Pages.Admin.AdminChange
    -> Evergreen.V74.AtChat.Pages.Admin.AdminChange
migrate_AtChat_Pages_Admin_AdminChange old =
    case old of
        Evergreen.V65.AtChat.Pages.Admin.ChangeUsers w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.ChangeUsers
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

        Evergreen.V65.AtChat.Pages.Admin.LogPageChanged w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Pages.Admin.LogPageChanged
                (migrate_AtChat_Id_Id w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (Array.map migrate_AtChat_LocalState_LogWithTime)
                    w3_x1
                )

        Evergreen.V65.AtChat.Pages.Admin.LoadUsers w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.LoadUsers
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (migrate_NonemptyDict_NonemptyDict migrate_AtChat_Id_Id identity)
                    w3_x0
                )

        Evergreen.V65.AtChat.Pages.Admin.LoadGuilds w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.LoadGuilds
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

        Evergreen.V65.AtChat.Pages.Admin.LoadDeletedGuilds w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.LoadDeletedGuilds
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

        Evergreen.V65.AtChat.Pages.Admin.LoadDmChannels w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.LoadDmChannels
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DmChannel))
                    w3_x0
                )

        Evergreen.V65.AtChat.Pages.Admin.LoadDiscordGuilds w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.LoadDiscordGuilds
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Discord_Id w3_p2_k
                                    , migrate_AtChat_LocalState_AdminData_DiscordGuild w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x0
                )

        Evergreen.V65.AtChat.Pages.Admin.LoadDiscordDmChannels w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.LoadDiscordDmChannels
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Discord_Id w3_p2_k
                                    , migrate_AtChat_LocalState_AdminData_DiscordDmChannel w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x0
                )

        Evergreen.V65.AtChat.Pages.Admin.LoadDiscordUsers w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.LoadDiscordUsers
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Discord_Id w3_p2_k
                                    , migrate_AtChat_LocalState_DiscordUserData_ForAdmin w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x0
                )

        Evergreen.V65.AtChat.Pages.Admin.LoadSlackWorkspaces w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.LoadSlackWorkspaces
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Slack_Id w3_p2_k
                                    , migrate_AtChat_LocalState_AdminData_SlackWorkspace w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x0
                )

        Evergreen.V65.AtChat.Pages.Admin.LoadSlackDmChannels w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.LoadSlackDmChannels
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Slack_Id w3_p2_k
                                    , migrate_AtChat_LocalState_AdminData_SlackDmChannel w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x0
                )

        Evergreen.V65.AtChat.Pages.Admin.LoadSessions w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.LoadSessions w3_x0

        Evergreen.V65.AtChat.Pages.Admin.LoadWebsocketCloseEvents w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.LoadWebsocketCloseEvents
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (Array.map migrate_AtChat_LocalState_WebsocketClosedEvent)
                    w3_x0
                )

        Evergreen.V65.AtChat.Pages.Admin.LoadOrphanedFiles w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.LoadOrphanedFiles w3_x0

        Evergreen.V65.AtChat.Pages.Admin.LoadToBackendLogs w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.LoadToBackendLogs w3_x0

        Evergreen.V65.AtChat.Pages.Admin.LoadBackendMsgLogs w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.LoadBackendMsgLogs w3_x0

        Evergreen.V65.AtChat.Pages.Admin.SetEmailNotificationsEnabled w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.SetEmailNotificationsEnabled w3_x0

        Evergreen.V65.AtChat.Pages.Admin.SetSignupsEnabled w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.SetSignupsEnabled w3_x0

        Evergreen.V65.AtChat.Pages.Admin.SetDiscordLinkingEnabled w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.SetDiscordLinkingEnabled w3_x0

        Evergreen.V65.AtChat.Pages.Admin.SetDiscordLinkLimit w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.SetDiscordLinkLimit w3_x0

        Evergreen.V65.AtChat.Pages.Admin.SetSlackLinkingEnabled w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.SetSlackLinkingEnabled w3_x0

        Evergreen.V65.AtChat.Pages.Admin.SetSlackLinkLimit w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.SetSlackLinkLimit w3_x0

        Evergreen.V65.AtChat.Pages.Admin.SetPrivateVapidKey w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.SetPrivateVapidKey (migrate_AtChat_LocalState_PrivateVapidKey w3_x0)

        Evergreen.V65.AtChat.Pages.Admin.SetPublicVapidKey w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.SetPublicVapidKey w3_x0

        Evergreen.V65.AtChat.Pages.Admin.SetOpenRouterKey w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.SetOpenRouterKey w3_x0

        Evergreen.V65.AtChat.Pages.Admin.SetNotifyAdminsToken w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.SetNotifyAdminsToken w3_x0

        Evergreen.V65.AtChat.Pages.Admin.SetNotifyAdminsBotUserId w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.SetNotifyAdminsBotUserId (Maybe.map migrate_AtChat_Id_Id w3_x0)

        Evergreen.V65.AtChat.Pages.Admin.SetPostmarkKey w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.SetPostmarkKey w3_x0

        Evergreen.V65.AtChat.Pages.Admin.DeleteDiscordDmChannel w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.DeleteDiscordDmChannel (migrate_AtChat_Discord_Id w3_x0)

        Evergreen.V65.AtChat.Pages.Admin.DeleteDiscordGuild w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.DeleteDiscordGuild (migrate_AtChat_Discord_Id w3_x0)

        Evergreen.V65.AtChat.Pages.Admin.DeleteSlackWorkspace w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.DeleteSlackWorkspace (migrate_AtChat_Slack_Id w3_x0)

        Evergreen.V65.AtChat.Pages.Admin.DeleteSlackDmChannel w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.DeleteSlackDmChannel (migrate_AtChat_Slack_Id w3_x0)

        Evergreen.V65.AtChat.Pages.Admin.DeleteGuild w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.DeleteGuild (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V65.AtChat.Pages.Admin.RestoreGuild w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.RestoreGuild (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V65.AtChat.Pages.Admin.StartReloadingDiscordGuildChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.Pages.Admin.StartReloadingDiscordGuildChannel
                w3_x0
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_Discord_Id w3_x2)
                (migrate_AtChat_Discord_Id w3_x3)

        Evergreen.V65.AtChat.Pages.Admin.StartReloadingDiscordDmChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Pages.Admin.StartReloadingDiscordDmChannel
                w3_x0
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_Discord_Id w3_x2)

        Evergreen.V65.AtChat.Pages.Admin.ReloadDiscordGuild w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.Pages.Admin.ReloadDiscordGuild
                (migrate_AtChat_Discord_Id w3_x0)
                (migrate_AtChat_Discord_Id w3_x1)
                w3_x2

        Evergreen.V65.AtChat.Pages.Admin.DisconnectClient w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.Pages.Admin.DisconnectClient w3_x0 w3_x1

        Evergreen.V65.AtChat.Pages.Admin.DeleteSession w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.DeleteSession w3_x0

        Evergreen.V65.AtChat.Pages.Admin.RegenerateServerSecret w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.RegenerateServerSecret w3_x0

        Evergreen.V65.AtChat.Pages.Admin.DeleteOrphanedFiles w3_x0 ->
            Evergreen.V74.AtChat.Pages.Admin.DeleteOrphanedFiles w3_x0


migrate_AtChat_Protocol_ChannelDataToDecrypt :
    Evergreen.V65.AtChat.Protocol.ChannelDataToDecrypt
    -> Evergreen.V74.AtChat.Protocol.ChannelDataToDecrypt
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
    Evergreen.V65.AtChat.Protocol.ChannelDataToEncrypt
    -> Evergreen.V74.AtChat.Protocol.ChannelDataToEncrypt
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


migrate_AtChat_VisibleMessages_PageRequest :
    Evergreen.V65.AtChat.VisibleMessages.PageRequest old_messageId
    -> Evergreen.V65.AtChat.VisibleMessages.PageRequest new_messageId
migrate_AtChat_VisibleMessages_PageRequest old =
    case old of
        Evergreen.V65.AtChat.VisibleMessages.PageBefore w3_x0 ->
            Evergreen.V65.AtChat.VisibleMessages.PageBefore (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V65.AtChat.VisibleMessages.PageFrom w3_x0 ->
            Evergreen.V65.AtChat.VisibleMessages.PageFrom (migrate_AtChat_Id_Id w3_x0)


migrate_AtChat_LocalState_LastBackup :
    Evergreen.V65.AtChat.LocalState.LastBackup
    -> Evergreen.V74.AtChat.LocalState.LastBackup
migrate_AtChat_LocalState_LastBackup old =
    { createdAt = old.createdAt
    , contents = migrate_AtChat_LocalState_BackupContents old.contents
    }


migrate_AtChat_LocalState_LoadingDiscordChannel :
    (old_messages -> new_messages)
    -> Evergreen.V65.AtChat.LocalState.LoadingDiscordChannel old_messages
    -> Evergreen.V74.AtChat.LocalState.LoadingDiscordChannel new_messages
migrate_AtChat_LocalState_LoadingDiscordChannel migrate_messages old =
    case old of
        Evergreen.V65.AtChat.LocalState.LoadingDiscordDmChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V74.AtChat.LocalState.LoadingDiscordDmChannel
                w3_x0
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_LocalState_LoadingDiscordChannelStep migrate_messages w3_x2)

        Evergreen.V65.AtChat.LocalState.LoadingDiscordGuildChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.LocalState.LoadingDiscordGuildChannel
                w3_x0
                (migrate_AtChat_Discord_Id w3_x1)
                (migrate_AtChat_Discord_Id w3_x2)
                (migrate_AtChat_LocalState_LoadingDiscordChannelStep migrate_messages w3_x3)


migrate_AtChat_Message_CallRecordingFile :
    (old_userId -> new_userId)
    -> Evergreen.V65.AtChat.Message.CallRecordingFile old_userId
    -> Evergreen.V65.AtChat.Message.CallRecordingFile new_userId
migrate_AtChat_Message_CallRecordingFile migrate_userId old =
    { recordedBy = migrate_userId old.recordedBy
    , name = old.name
    , startedAt = old.startedAt
    , endedAt = old.endedAt
    , size = old.size
    , uploaded = old.uploaded
    }


migrate_AtChat_Pages_Admin_InitAdminData :
    Evergreen.V65.AtChat.Pages.Admin.InitAdminData
    -> Evergreen.V74.AtChat.Pages.Admin.InitAdminData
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
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Discord_Id w3_p1_k
                    , migrate_AtChat_LocalState_LoadingDiscordChannel identity w3_p1_v
                    )
                )
                (SeqDict.toList old.loadingDiscordChannels)
            )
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
    Evergreen.V65.AtChat.Protocol.RepliedToData
    -> Evergreen.V74.AtChat.Protocol.RepliedToData
migrate_AtChat_Protocol_RepliedToData old =
    case old of
        Evergreen.V65.AtChat.Protocol.NoReplyData ->
            Evergreen.V74.AtChat.Protocol.NoReplyData

        Evergreen.V65.AtChat.Protocol.RepliedToMessage w3_x0 ->
            Evergreen.V74.AtChat.Protocol.RepliedToMessage
                (migrate_AtChat_Message_Message migrate_AtChat_Id_Id migrate_AtChat_Id_Id w3_x0)

        Evergreen.V65.AtChat.Protocol.RepliedToThreadMessage w3_x0 ->
            Evergreen.V74.AtChat.Protocol.RepliedToThreadMessage
                (migrate_AtChat_Message_Message migrate_AtChat_Id_Id migrate_AtChat_Id_Id w3_x0)

        Evergreen.V65.AtChat.Protocol.RepliedToGame w3_x0 ->
            Evergreen.V74.AtChat.Protocol.RepliedToGame w3_x0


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


migrate_AtChat_LocalState_AdminDataStatus :
    (old_a -> new_a)
    -> Evergreen.V65.AtChat.LocalState.AdminDataStatus old_a
    -> Evergreen.V74.AtChat.LocalState.AdminDataStatus new_a
migrate_AtChat_LocalState_AdminDataStatus migrate_a old =
    case old of
        Evergreen.V65.AtChat.LocalState.AdminDataNotLoaded ->
            Evergreen.V74.AtChat.LocalState.AdminDataNotLoaded

        Evergreen.V65.AtChat.LocalState.AdminDataLoading ->
            Evergreen.V74.AtChat.LocalState.AdminDataLoading

        Evergreen.V65.AtChat.LocalState.AdminDataLoaded w3_x0 ->
            Evergreen.V74.AtChat.LocalState.AdminDataLoaded (migrate_a w3_x0)


migrate_AtChat_LocalState_AdminData_DeletedGuild :
    Evergreen.V65.AtChat.LocalState.AdminData_DeletedGuild
    -> Evergreen.V74.AtChat.LocalState.AdminData_DeletedGuild
migrate_AtChat_LocalState_AdminData_DeletedGuild old =
    { name = old.name
    , owner = migrate_AtChat_Id_Id old.owner
    , memberCount = old.memberCount
    , deletedAt = old.deletedAt
    }


migrate_AtChat_LocalState_AdminData_DiscordDmChannel :
    Evergreen.V65.AtChat.LocalState.AdminData_DiscordDmChannel
    -> Evergreen.V74.AtChat.LocalState.AdminData_DiscordDmChannel
migrate_AtChat_LocalState_AdminData_DiscordDmChannel old =
    { members = migrate_NonemptyDict_NonemptyDict migrate_AtChat_Discord_Id identity old.members
    , messageCount = old.messageCount
    , firstMessage =
        Maybe.map
            (migrate_AtChat_Message_Message migrate_AtChat_Discord_Id migrate_AtChat_Discord_Id)
            old.firstMessage
    }


migrate_AtChat_LocalState_AdminData_DiscordGuild :
    Evergreen.V65.AtChat.LocalState.AdminData_DiscordGuild
    -> Evergreen.V74.AtChat.LocalState.AdminData_DiscordGuild
migrate_AtChat_LocalState_AdminData_DiscordGuild old =
    { name = old.name
    , channels =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Discord_Id w3_p1_k, migrate_AtChat_LocalState_AdminData_DiscordChannel w3_p1_v )
                )
                (SeqDict.toList old.channels)
            )
    , membersAndOwner =
        migrate_AtChat_MembersAndOwner_MembersAndOwner
            migrate_AtChat_Discord_Id
            (\w3_r2 ->
                { joinedAt = w3_r2.joinedAt
                , roles = SeqSet.fromList (List.map migrate_AtChat_Discord_Id (SeqSet.toList w3_r2.roles))
                }
            )
            old.membersAndOwner
    , roles =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Discord_Id w3_p1_k, migrate_AtChat_LocalState_DiscordRole w3_p1_v )
                )
                (SeqDict.toList old.roles)
            )
    }


migrate_AtChat_LocalState_AdminData_DmChannel :
    Evergreen.V65.AtChat.LocalState.AdminData_DmChannel
    -> Evergreen.V74.AtChat.LocalState.AdminData_DmChannel
migrate_AtChat_LocalState_AdminData_DmChannel old =
    { messageCount = old.messageCount
    , threadCount = old.threadCount
    }


migrate_AtChat_LocalState_AdminData_Guild :
    Evergreen.V65.AtChat.LocalState.AdminData_Guild
    -> Evergreen.V74.AtChat.LocalState.AdminData_Guild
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
    Evergreen.V65.AtChat.LocalState.AdminData_SlackDmChannel
    -> Evergreen.V74.AtChat.LocalState.AdminData_SlackDmChannel
migrate_AtChat_LocalState_AdminData_SlackDmChannel old =
    { teamId = migrate_AtChat_Slack_Id old.teamId
    , members = List.map (\w3_r2 -> { id = migrate_AtChat_Slack_Id w3_r2.id, name = w3_r2.name }) old.members
    , messageCount = old.messageCount
    , firstMessage =
        Maybe.map
            (migrate_AtChat_Message_Message migrate_AtChat_Slack_Id migrate_AtChat_Slack_Id)
            old.firstMessage
    }


migrate_AtChat_LocalState_AdminData_SlackWorkspace :
    Evergreen.V65.AtChat.LocalState.AdminData_SlackWorkspace
    -> Evergreen.V74.AtChat.LocalState.AdminData_SlackWorkspace
migrate_AtChat_LocalState_AdminData_SlackWorkspace old =
    { name = old.name
    , domain = old.domain
    , channels =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Slack_Id w3_p1_k
                    , (\w3_r2 ->
                        { name = w3_r2.name
                        , isPrivate = w3_r2.isPrivate
                        , linkedMembers =
                            SeqSet.fromList
                                (List.map migrate_AtChat_Slack_Id (SeqSet.toList w3_r2.linkedMembers))
                        , messageCount = w3_r2.messageCount
                        , firstMessage =
                            Maybe.map
                                (migrate_AtChat_Message_Message migrate_AtChat_Slack_Id migrate_AtChat_Slack_Id)
                                w3_r2.firstMessage
                        }
                      )
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.channels)
            )
    , linkedUsers =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Slack_Id w3_p1_k
                    , (\w3_r2 -> { name = w3_r2.name, linkedTo = migrate_AtChat_Id_Id w3_r2.linkedTo }) w3_p1_v
                    )
                )
                (SeqDict.toList old.linkedUsers)
            )
    , userCount = old.userCount
    }


migrate_AtChat_LocalState_ConnectionData :
    Evergreen.V65.AtChat.LocalState.ConnectionData
    -> Evergreen.V74.AtChat.LocalState.ConnectionData
migrate_AtChat_LocalState_ConnectionData old =
    { lastRequest = migrate_AtChat_LocalState_LastRequest old.lastRequest
    , call = migrate_AtChat_LocalState_CallStatus old.call
    , remoteCallData = old.remoteCallData
    , currentlyViewing = old.currentlyViewing
    , peerToPeerFiles = old.peerToPeerFiles
    }


migrate_AtChat_LocalState_DeleteOrphanedFilesStatus :
    Evergreen.V65.AtChat.LocalState.DeleteOrphanedFilesStatus
    -> Evergreen.V74.AtChat.LocalState.DeleteOrphanedFilesStatus
migrate_AtChat_LocalState_DeleteOrphanedFilesStatus old =
    case old of
        Evergreen.V65.AtChat.LocalState.NotDeletingOrphanedFiles ->
            Evergreen.V74.AtChat.LocalState.NotDeletingOrphanedFiles

        Evergreen.V65.AtChat.LocalState.DeletingOrphanedFiles ->
            Evergreen.V74.AtChat.LocalState.DeletingOrphanedFiles

        Evergreen.V65.AtChat.LocalState.DeletingOrphanedFilesFailed w3_x0 ->
            Evergreen.V74.AtChat.LocalState.DeletingOrphanedFilesFailed w3_x0


migrate_AtChat_LocalState_DiscordUserData_ForAdmin :
    Evergreen.V65.AtChat.LocalState.DiscordUserData_ForAdmin
    -> Evergreen.V74.AtChat.LocalState.DiscordUserData_ForAdmin
migrate_AtChat_LocalState_DiscordUserData_ForAdmin old =
    case old of
        Evergreen.V65.AtChat.LocalState.BasicData_ForAdmin w3_x0 ->
            Evergreen.V74.AtChat.LocalState.BasicData_ForAdmin w3_x0

        Evergreen.V65.AtChat.LocalState.FullData_ForAdmin w3_x0 ->
            Evergreen.V74.AtChat.LocalState.FullData_ForAdmin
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

        Evergreen.V65.AtChat.LocalState.NeedsAuthAgain_ForAdmin w3_x0 ->
            Evergreen.V74.AtChat.LocalState.NeedsAuthAgain_ForAdmin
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
    Evergreen.V65.AtChat.LocalState.LogWithTime
    -> Evergreen.V74.AtChat.LocalState.LogWithTime
migrate_AtChat_LocalState_LogWithTime old =
    { time = old.time
    , log = old.log
    }


migrate_AtChat_LocalState_PrivateVapidKey :
    Evergreen.V65.AtChat.LocalState.PrivateVapidKey
    -> Evergreen.V74.AtChat.LocalState.PrivateVapidKey
migrate_AtChat_LocalState_PrivateVapidKey old =
    case old of
        Evergreen.V65.AtChat.LocalState.PrivateVapidKey w3_x0 ->
            Evergreen.V74.AtChat.LocalState.PrivateVapidKey w3_x0


migrate_AtChat_LocalState_ServerSecretStatus :
    Evergreen.V65.AtChat.LocalState.ServerSecretStatus
    -> Evergreen.V74.AtChat.LocalState.ServerSecretStatus
migrate_AtChat_LocalState_ServerSecretStatus old =
    case old of
        Evergreen.V65.AtChat.LocalState.NotBeingRegenerated w3_x0 ->
            Evergreen.V74.AtChat.LocalState.NotBeingRegenerated w3_x0

        Evergreen.V65.AtChat.LocalState.BeingRegenerated ->
            Evergreen.V74.AtChat.LocalState.BeingRegenerated

        Evergreen.V65.AtChat.LocalState.RegenerationFailed w3_x0 ->
            Evergreen.V74.AtChat.LocalState.RegenerationFailed w3_x0


migrate_AtChat_LocalState_WebsocketClosedEvent :
    Evergreen.V65.AtChat.LocalState.WebsocketClosedEvent
    -> Evergreen.V74.AtChat.LocalState.WebsocketClosedEvent
migrate_AtChat_LocalState_WebsocketClosedEvent old =
    case old of
        Evergreen.V65.AtChat.LocalState.WebsocketClosed_CloseAndReopenForUser w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.LocalState.WebsocketClosed_CloseAndReopenForUser
                (migrate_AtChat_Discord_Id w3_x0)
                w3_x1

        Evergreen.V65.AtChat.LocalState.WebsocketClosed_UnlinkDiscordUser w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.LocalState.WebsocketClosed_UnlinkDiscordUser (migrate_AtChat_Discord_Id w3_x0) w3_x1

        Evergreen.V65.AtChat.LocalState.WebsocketClosed_ClosedByBackendForUser w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.LocalState.WebsocketClosed_ClosedByBackendForUser
                (migrate_AtChat_Discord_Id w3_x0)
                w3_x1

        Evergreen.V65.AtChat.LocalState.WebsocketClosed_ListenCloseEvent w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V74.AtChat.LocalState.WebsocketClosed_ListenCloseEvent
                (migrate_AtChat_Discord_Id w3_x0)
                w3_x1
                w3_x2
                w3_x3


migrate_AtChat_LocalState_WordSpellingGameStatus :
    Evergreen.V65.AtChat.LocalState.WordSpellingGameStatus
    -> Evergreen.V74.AtChat.LocalState.WordSpellingGameStatus
migrate_AtChat_LocalState_WordSpellingGameStatus old =
    case old of
        Evergreen.V65.AtChat.LocalState.WordSpellingGameStatus_NotLoaded ->
            Evergreen.V74.AtChat.LocalState.WordSpellingGameStatus_NotLoaded

        Evergreen.V65.AtChat.LocalState.WordSpellingGameStatus_Loading ->
            Evergreen.V74.AtChat.LocalState.WordSpellingGameStatus_Loading

        Evergreen.V65.AtChat.LocalState.WordSpellingGameStatus_Error w3_x0 ->
            Evergreen.V74.AtChat.LocalState.WordSpellingGameStatus_Error w3_x0

        Evergreen.V65.AtChat.LocalState.WordSpellingGameStatus_Loaded ->
            Evergreen.V74.AtChat.LocalState.WordSpellingGameStatus_Loaded


migrate_AtChat_Pagination_Pagination :
    (old_a -> new_a)
    -> Evergreen.V65.AtChat.Pagination.Pagination old_a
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


migrate_AtChat_Drawing_Drawing :
    (old_userId -> new_userId)
    -> Evergreen.V65.AtChat.Drawing.Drawing old_userId
    -> Evergreen.V65.AtChat.Drawing.Drawing new_userId
migrate_AtChat_Drawing_Drawing migrate_userId old =
    { finished = List.map (\w3_r2 -> { createdBy = migrate_userId w3_r2.createdBy, points = w3_r2.points }) old.finished
    , inProgress =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_userId w3_p1_k, w3_p1_v )) (SeqDict.toList old.inProgress))
    , undone =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_userId w3_p1_k, w3_p1_v )) (SeqDict.toList old.undone))
    }


migrate_AtChat_LocalState_Archived :
    Evergreen.V65.AtChat.LocalState.Archived
    -> Evergreen.V74.AtChat.LocalState.Archived
migrate_AtChat_LocalState_Archived old =
    { archivedAt = old.archivedAt
    , archivedBy = migrate_AtChat_Id_Id old.archivedBy
    }


migrate_AtChat_MessageArray_Run :
    (old_userId -> new_userId)
    -> (old_channelId -> new_channelId)
    -> Evergreen.V65.AtChat.MessageArray.Run old_messageId old_userId old_channelId
    -> Evergreen.V65.AtChat.MessageArray.Run new_messageId new_userId new_channelId
migrate_AtChat_MessageArray_Run migrate_userId migrate_channelId old =
    { start = old.start
    , values = Array.map (migrate_AtChat_Message_Message migrate_userId migrate_channelId) old.values
    }


migrate_AtChat_Message_CallStartedData :
    (old_userId -> new_userId)
    -> Evergreen.V65.AtChat.Message.CallStartedData old_userId
    -> Evergreen.V65.AtChat.Message.CallStartedData new_userId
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
    -> Evergreen.V65.AtChat.Message.EncryptedUserTextMessageData old_messageId old_userId
    -> Evergreen.V65.AtChat.Message.EncryptedUserTextMessageData new_messageId new_userId
migrate_AtChat_Message_EncryptedUserTextMessageData migrate_userId old =
    { createdAt = old.createdAt
    , createdBy = migrate_userId old.createdBy
    , content = migrate_AtChat_Encryption_EncryptedData old.content
    , fileHashes = old.fileHashes
    , reactions = SeqDict.map (\_ -> migrate_NonemptySet_NonemptySet migrate_userId) old.reactions
    , editedAt = old.editedAt
    , repliedTo = migrate_AtChat_Message_RepliedTo old.repliedTo
    , drawings = Maybe.map (migrate_AtChat_Message_UserTextMessageDrawings migrate_userId) old.drawings
    }


migrate_AtChat_Message_GameStartedData :
    (old_userId -> new_userId)
    -> Evergreen.V65.AtChat.Message.GameStartedData old_userId
    -> Evergreen.V65.AtChat.Message.GameStartedData new_userId
migrate_AtChat_Message_GameStartedData migrate_userId old =
    { startedAt = old.startedAt
    , startedBy = migrate_userId old.startedBy
    , reactions = SeqDict.map (\_ -> migrate_NonemptySet_NonemptySet migrate_userId) old.reactions
    , gameType = old.gameType
    , timestampDrawings = migrate_AtChat_Drawing_Drawing migrate_userId old.timestampDrawings
    , cardDrawings = migrate_AtChat_Drawing_Drawing migrate_userId old.cardDrawings
    }


migrate_AtChat_Message_UserTextMessageData :
    (old_userId -> new_userId)
    -> (old_channelId -> new_channelId)
    -> Evergreen.V65.AtChat.Message.UserTextMessageData old_messageId old_userId old_channelId
    -> Evergreen.V65.AtChat.Message.UserTextMessageData new_messageId new_userId new_channelId
migrate_AtChat_Message_UserTextMessageData migrate_userId migrate_channelId old =
    { createdAt = old.createdAt
    , createdBy = migrate_userId old.createdBy
    , content = migrate_AtChat_Message_MessageContent migrate_userId migrate_channelId old.content
    , reactions = SeqDict.map (\_ -> migrate_NonemptySet_NonemptySet migrate_userId) old.reactions
    , editedAt = old.editedAt
    , repliedTo = migrate_AtChat_Message_RepliedTo old.repliedTo
    , drawings = Maybe.map (migrate_AtChat_Message_UserTextMessageDrawings migrate_userId) old.drawings
    }


migrate_AtChat_Pages_Admin_EditedBackendUser :
    Evergreen.V65.AtChat.Pages.Admin.EditedBackendUser
    -> Evergreen.V74.AtChat.Pages.Admin.EditedBackendUser
migrate_AtChat_Pages_Admin_EditedBackendUser old =
    { name = old.name
    , email = old.email
    , isAdmin = old.isAdmin
    , createdAt = old.createdAt
    , deleteAccountAt = old.deleteAccountAt
    }


migrate_AtChat_LocalState_BackupContents :
    Evergreen.V65.AtChat.LocalState.BackupContents
    -> Evergreen.V74.AtChat.LocalState.BackupContents
migrate_AtChat_LocalState_BackupContents old =
    case old of
        Evergreen.V65.AtChat.LocalState.FullBackup ->
            Evergreen.V74.AtChat.LocalState.FullBackup

        Evergreen.V65.AtChat.LocalState.SubsetBackup ->
            Evergreen.V74.AtChat.LocalState.SubsetBackup


migrate_AtChat_LocalState_LoadingDiscordChannelStep :
    (old_messages -> new_messages)
    -> Evergreen.V65.AtChat.LocalState.LoadingDiscordChannelStep old_messages
    -> Evergreen.V74.AtChat.LocalState.LoadingDiscordChannelStep new_messages
migrate_AtChat_LocalState_LoadingDiscordChannelStep migrate_messages old =
    case old of
        Evergreen.V65.AtChat.LocalState.LoadingDiscordChannelMessages ->
            Evergreen.V74.AtChat.LocalState.LoadingDiscordChannelMessages

        Evergreen.V65.AtChat.LocalState.LoadingDiscordChannelMessagesFailed w3_x0 ->
            Evergreen.V74.AtChat.LocalState.LoadingDiscordChannelMessagesFailed w3_x0

        Evergreen.V65.AtChat.LocalState.LoadingDiscordChannelAttachments w3_x0 w3_x1 ->
            Evergreen.V74.AtChat.LocalState.LoadingDiscordChannelAttachments w3_x0 (migrate_messages w3_x1)


migrate_AtChat_Pages_Admin_TypeThatIsAlwaysInvalid :
    Evergreen.V65.AtChat.Pages.Admin.TypeThatIsAlwaysInvalid
    -> Evergreen.V74.AtChat.Pages.Admin.TypeThatIsAlwaysInvalid
migrate_AtChat_Pages_Admin_TypeThatIsAlwaysInvalid old =
    case old of
        Evergreen.V65.AtChat.Pages.Admin.TypeThatIsAlwaysInvalid ->
            Evergreen.V74.AtChat.Pages.Admin.TypeThatIsAlwaysInvalid


migrate_AtChat_LocalState_AdminData_DiscordChannel :
    Evergreen.V65.AtChat.LocalState.AdminData_DiscordChannel
    -> Evergreen.V74.AtChat.LocalState.AdminData_DiscordChannel
migrate_AtChat_LocalState_AdminData_DiscordChannel old =
    { name = old.name
    , messageCount = old.messageCount
    , threadCount = old.threadCount
    , threadMessageCount = old.threadMessageCount
    , firstMessage =
        Maybe.map
            (migrate_AtChat_Message_Message migrate_AtChat_Discord_Id migrate_AtChat_Discord_Id)
            old.firstMessage
    , permissionOverwrites = old.permissionOverwrites
    }


migrate_AtChat_LocalState_AdminData_GuildChannel :
    Evergreen.V65.AtChat.LocalState.AdminData_GuildChannel
    -> Evergreen.V74.AtChat.LocalState.AdminData_GuildChannel
migrate_AtChat_LocalState_AdminData_GuildChannel old =
    { name = old.name
    , messageCount = old.messageCount
    }


migrate_AtChat_LocalState_CallStatus :
    Evergreen.V65.AtChat.LocalState.CallStatus
    -> Evergreen.V74.AtChat.LocalState.CallStatus
migrate_AtChat_LocalState_CallStatus old =
    case old of
        Evergreen.V65.AtChat.LocalState.NotInCall ->
            Evergreen.V74.AtChat.LocalState.NotInCall

        Evergreen.V65.AtChat.LocalState.ConnectedToCall w3_x0 ->
            Evergreen.V74.AtChat.LocalState.ConnectedToCall w3_x0


migrate_AtChat_LocalState_LastRequest :
    Evergreen.V65.AtChat.LocalState.LastRequest
    -> Evergreen.V74.AtChat.LocalState.LastRequest
migrate_AtChat_LocalState_LastRequest old =
    case old of
        Evergreen.V65.AtChat.LocalState.NoRequestsMade ->
            Evergreen.V74.AtChat.LocalState.NoRequestsMade

        Evergreen.V65.AtChat.LocalState.LastRequest w3_x0 ->
            Evergreen.V74.AtChat.LocalState.LastRequest w3_x0


migrate_AtChat_LocalState_DiscordGatewayStatus :
    Evergreen.V65.AtChat.LocalState.DiscordGatewayStatus
    -> Evergreen.V74.AtChat.LocalState.DiscordGatewayStatus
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


migrate_AtChat_Message_CallRecording :
    (old_userId -> new_userId)
    -> Evergreen.V65.AtChat.Message.CallRecording old_userId
    -> Evergreen.V65.AtChat.Message.CallRecording new_userId
migrate_AtChat_Message_CallRecording migrate_userId old =
    { startedAt = old.startedAt
    , participants = migrate_NonemptySet_NonemptySet migrate_userId old.participants
    , files = List.map (migrate_AtChat_Message_CallRecordingFile migrate_userId) old.files
    , finishedUploading = SeqSet.fromList (List.map migrate_userId (SeqSet.toList old.finishedUploading))
    , zip = old.zip
    }


migrate_AtChat_Message_RepliedTo :
    Evergreen.V65.AtChat.Message.RepliedTo old_messageId
    -> Evergreen.V65.AtChat.Message.RepliedTo new_messageId
migrate_AtChat_Message_RepliedTo old =
    case old of
        Evergreen.V65.AtChat.Message.NoReply ->
            Evergreen.V65.AtChat.Message.NoReply

        Evergreen.V65.AtChat.Message.RepliedToMessage w3_x0 ->
            Evergreen.V65.AtChat.Message.RepliedToMessage (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V65.AtChat.Message.RepliedToGame w3_x0 w3_x1 ->
            Evergreen.V65.AtChat.Message.RepliedToGame (migrate_AtChat_Id_Id w3_x0) w3_x1


migrate_AtChat_Message_UserTextMessageDrawings :
    (old_userId -> new_userId)
    -> Evergreen.V65.AtChat.Message.UserTextMessageDrawings old_userId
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
