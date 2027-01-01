module Evergreen.Migrate.V70 exposing (migrate_Ui_ScreenRecording, migrate_WebViewer_Picture, model)

{-| How a Model saved by version 69 becomes one of version 70 (changed: AudioFile.Format, Main.Model, Reddit.Types.UiId, Reddit.Visit, Replay.Model, Replay.Types.UiId, Ui.ElementCompact, UiId.App, UiId.UiId, Workers.Job; new: AuditLog.AuditLog, AuditLog.Entries, AuditLog.Entry, AuditLog.EntryId, AuditLog.Part, AuditLog.Reader, AuditLog.ReaderState, AuditLog.Source, Doom.Controls, Doom.Download, Doom.Game, Doom.Machine.Machine, Doom.Machine.Running, Doom.Model, Doom.Notice, Doom.Screen.Colors, Doom.Sounds.Effect, Doom.Sounds.Progress, Doom.Sounds.Song, Doom.Sounds.Sound, Doom.Sounds.Sounds, Doom.Types.Action, Doom.Types.UiId, Doom.Wads.Packed, ElmDoom.Angle.Angle, ElmDoom.Audio.Music.Info, ElmDoom.Audio.Sound.Channel, ElmDoom.Audio.Sound.Model, ElmDoom.Audio.Sound.SfxLump, ElmDoom.Automap.Model, ElmDoom.Automap.Point, ElmDoom.Automap.State, ElmDoom.Config.Bindings, ElmDoom.Config.Settings, ElmDoom.Data.Data, ElmDoom.Defs.Ammo, ElmDoom.Defs.GameMode, ElmDoom.Defs.PlayerState, ElmDoom.Defs.Skill, ElmDoom.Defs.Weapon, ElmDoom.Demo.Demo, ElmDoom.Demo.Header, ElmDoom.Engine.Model, ElmDoom.Event.Event, ElmDoom.Finale.CastState, ElmDoom.Finale.Internal, ElmDoom.Finale.Model, ElmDoom.Finale.Stage, ElmDoom.Fixed.Fixed, ElmDoom.Game.Game, ElmDoom.Game.GameAction, ElmDoom.Game.GameState, ElmDoom.Gfx.Gfx, ElmDoom.Hud.Messages.Line, ElmDoom.Hud.Messages.Model, ElmDoom.Hud.Messages.State, ElmDoom.Hud.StatusBar.Cheat, ElmDoom.Hud.StatusBar.Cheats, ElmDoom.Hud.StatusBar.Face, ElmDoom.Hud.StatusBar.Graphics, ElmDoom.Hud.StatusBar.Model, ElmDoom.Hud.StatusBar.ReadyAmmo, ElmDoom.Hud.StatusBar.State, ElmDoom.Info.MobjType.MobjType, ElmDoom.Info.Sfx.Sfx, ElmDoom.Info.Sprite.Sprite, ElmDoom.Info.State.State, ElmDoom.Input.Bindings, ElmDoom.Input.Controls, ElmDoom.Intermission.AnimState, ElmDoom.Intermission.Context, ElmDoom.Intermission.Intermission, ElmDoom.Intermission.Stage, ElmDoom.Intermission.Statics, ElmDoom.Intermission.WbPlayer, ElmDoom.Intermission.WbStart, ElmDoom.Level.Box, ElmDoom.Level.Level, ElmDoom.Level.LineId, ElmDoom.Level.MapThing, ElmDoom.Level.SectorId, ElmDoom.Level.SubsectorId, ElmDoom.Menu.Menu, ElmDoom.Menu.MenuId, ElmDoom.Menu.Message, ElmDoom.Menu.MessageRoutine, ElmDoom.Menu.Model, ElmDoom.Menu.Settings, ElmDoom.Mobj.Mobj, ElmDoom.Mobj.ThinkerId, ElmDoom.Play.Env.Env, ElmDoom.Play.Env.Hooks, ElmDoom.Play.Env.Params, ElmDoom.Play.Setup.BodyQue, ElmDoom.Player.Player, ElmDoom.Player.PspDef, ElmDoom.Random.Rng, ElmDoom.Render.Data.Item, ElmDoom.Render.Data.Precache, ElmDoom.Render.Data.RenderData, ElmDoom.Render.Internal.Cache, ElmDoom.Render.Internal.Flats, ElmDoom.Render.Internal.Lumps, ElmDoom.Render.Internal.RenderData, ElmDoom.Render.Internal.Static, ElmDoom.Render.Internal.Textures, ElmDoom.Render.Internal.View, ElmDoom.Shell.Gs, ElmDoom.Shell.Model, ElmDoom.Shell.Shell, ElmDoom.Sound.Event, ElmDoom.Sound.Moment, ElmDoom.Sound.Origin, ElmDoom.Sound.Spot, ElmDoom.Thinker.Ceiling, ElmDoom.Thinker.CeilingType, ElmDoom.Thinker.Door, ElmDoom.Thinker.DoorType, ElmDoom.Thinker.FireFlicker, ElmDoom.Thinker.FloorMove, ElmDoom.Thinker.FloorType, ElmDoom.Thinker.Glow, ElmDoom.Thinker.LightFlash, ElmDoom.Thinker.Plat, ElmDoom.Thinker.PlatStatus, ElmDoom.Thinker.PlatType, ElmDoom.Thinker.Strobe, ElmDoom.Thinker.Thinker, ElmDoom.Ticcmd.Ticcmd, ElmDoom.Video.Framebuffer, ElmDoom.Video.Internal.Framebuffer, ElmDoom.Video.Patch, ElmDoom.Video.Post, ElmDoom.Wad.Wad, ElmDoom.Wipe.Melt, ElmDoom.World.BlockmapHeader, ElmDoom.World.Button, ElmDoom.World.ButtonWhere, ElmDoom.World.Divline, ElmDoom.World.Exit, ElmDoom.World.ItemRespawn, ElmDoom.World.LineState, ElmDoom.World.Scratch, ElmDoom.World.SectorState, ElmDoom.World.SideState, ElmDoom.World.World, Reddit.Problem, Replay.LogPage, TextCursor.Cursor, TextCursor.Position).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. Where there's a guess
after it, check that, and delete the word and its comment. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V70.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 70 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V59.Aac, Evergreen.V64.About.Types, Evergreen.V60.AppList, Evergreen.V69.AsciiCollab, Evergreen.V69.AsciiCollab.LocalGrid, Evergreen.V69.AsciiCollab.Types, Evergreen.V59.AtChat.BackendMsgLog, Evergreen.V65.AtChat.Call, Evergreen.V59.AtChat.ChannelDescription, Evergreen.V59.AtChat.ChannelName, Evergreen.V59.AtChat.CssPixels, Evergreen.V64.AtChat.CustomEmoji, Evergreen.V59.AtChat.Discord, Evergreen.V59.AtChat.DiscordUserData, Evergreen.V65.AtChat.DmChannel, Evergreen.V65.AtChat.DmChannelId, Evergreen.V65.AtChat.Drawing, Evergreen.V59.AtChat.Effect.Http, Evergreen.V59.AtChat.Effect.Lamdera, Evergreen.V59.AtChat.Effect.Time, Evergreen.V59.AtChat.Effect.Websocket, Evergreen.V59.AtChat.EmailAddress, Evergreen.V64.AtChat.Embed, Evergreen.V65.AtChat.Emoji, Evergreen.V59.AtChat.Encryption, Evergreen.V59.AtChat.FileName, Evergreen.V64.AtChat.FileStatus, Evergreen.V65.AtChat.Game, Evergreen.V65.AtChat.Go, Evergreen.V59.AtChat.GuildName, Evergreen.V65.AtChat.Id, Evergreen.V59.AtChat.IdArray, Evergreen.V65.AtChat.LinkedAndOtherDiscordUsers, Evergreen.V59.AtChat.Local, Evergreen.V65.AtChat.LocalState, Evergreen.V65.AtChat.Log, Evergreen.V59.AtChat.MembersAndOwner, Evergreen.V65.AtChat.Message, Evergreen.V65.AtChat.MessageArray, Evergreen.V65.AtChat.MuteSettings, Evergreen.V65.AtChat.Pages.Admin, Evergreen.V65.AtChat.Pagination, Evergreen.V65.AtChat.PeerToPeer, Evergreen.V59.AtChat.PersonName, Evergreen.V59.AtChat.Ports, Evergreen.V59.AtChat.Postmark, Evergreen.V65.AtChat.Protocol, Evergreen.V59.AtChat.Range, Evergreen.V65.AtChat.RichText, Evergreen.V59.AtChat.SafeFloat, Evergreen.V59.AtChat.SecretId, Evergreen.V59.AtChat.SessionIdHash, Evergreen.V65.AtChat.SetViewing, Evergreen.V65.AtChat.SheepGame, Evergreen.V59.AtChat.Slack, Evergreen.V64.AtChat.Sticker, Evergreen.V65.AtChat.TextEditor, Evergreen.V65.AtChat.Thread, Evergreen.V59.AtChat.TimeInMinutes, Evergreen.V65.AtChat.ToBackendLog, Evergreen.V69.AtChat.Types, Evergreen.V59.AtChat.UInt64, Evergreen.V59.AtChat.Url, Evergreen.V65.AtChat.User, Evergreen.V59.AtChat.UserAgent, Evergreen.V59.AtChat.UserColor, Evergreen.V65.AtChat.UserSession, Evergreen.V65.AtChat.VisibleMessages, Evergreen.V65.AtChat.WordSpellingGame, Evergreen.V59.AtChat.X25519, Evergreen.V63.Atlas, Evergreen.V63.Audio.SourceId, Evergreen.V63.Blogs.PostId, Evergreen.V69.Blogs.Types, Evergreen.V64.Bluesky, Evergreen.V63.Bluesky.Api, Evergreen.V63.Bluesky.Did, Evergreen.V63.Bluesky.PostUri, Evergreen.V69.Bluesky.Types, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V69.Calculator, Evergreen.V69.Calculator.Types, Evergreen.V63.Calendar, Evergreen.V61.Calendar.ICal, Evergreen.V63.Calendar.LinkId, Evergreen.V69.Calendar.Types, Evergreen.V61.Calendar.Zone, Evergreen.V64.Chess, Evergreen.V63.Chess.Api, Evergreen.V64.Chess.Board, Evergreen.V59.Chess.Bot, Evergreen.V63.Chess.Computer, Evergreen.V63.Chess.GameId, Evergreen.V63.Chess.History, Evergreen.V59.Chess.Rules, Evergreen.V59.Chess.Sounds, Evergreen.V59.Chess.Stream, Evergreen.V69.Chess.Types, Evergreen.V63.Chess.UserId, Evergreen.V69.Code, Evergreen.V34.Code.Annotate, Evergreen.V60.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V60.Code.Module, Evergreen.V63.Code.StashId, Evergreen.V69.Code.Types, Evergreen.V60.Code.Undo, Evergreen.V66.CodeEditor, Evergreen.V60.CodeEditor.Declarations, Evergreen.V66.CodeEditor.Document, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V60.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V60.Compiler.Parse.Declaration, Evergreen.V60.Compiler.Parse.Module, Evergreen.V64.Coord, Evergreen.V29.Data.Map, Evergreen.V64.Display, Evergreen.V53.Drawing, Evergreen.V69.Editor, Evergreen.V69.Editor.Types, Evergreen.V63.Effect, Evergreen.V66.ElmSyntax, Evergreen.V69.Elmboy, Evergreen.V69.Email, Evergreen.V63.Email.Imap, Evergreen.V69.Email.Types, Evergreen.V63.Email.Uid, Evergreen.V56.Emoji, Evergreen.V64.FilePicker.Types, Evergreen.V57.GameBoy.Catalogue, Evergreen.V69.GameBoy.Types, Evergreen.V59.Generated.PackageSources, Evergreen.V63.Git.CommitHash, Evergreen.V69.Git.Types, Evergreen.V69.GoGame, Evergreen.V68.GoGame.Bot, Evergreen.V68.GoGame.Rules, Evergreen.V69.GoGame.Types, Evergreen.V69.HackerNews, Evergreen.V69.HackerNews.Types, Evergreen.V46.HostMessage, Evergreen.V64.Image, Evergreen.V65.ImageCache, Evergreen.V68.Inspect, Evergreen.V69.Install, Evergreen.V69.Install.Types, Evergreen.V68.Interpreter.Machine, Evergreen.V68.Interpreter.Program, Evergreen.V69.Interpreter.Shims, Evergreen.V60.Interpreter.Syntax, Evergreen.V68.Interpreter.Types, Evergreen.V57.Layout, Evergreen.V64.LiveVideo, Evergreen.V69.MediaViewer.Types, Evergreen.V65.Microphone, Evergreen.V69.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V69.MidiViewer.Types, Evergreen.V57.ModelViewer, Evergreen.V69.ModelViewer.Types, Evergreen.V56.Mp3, Evergreen.V61.Mp4, Evergreen.V68.MsgHistory, Evergreen.V56.Music.Archive, Evergreen.V63.Music.SongId, Evergreen.V69.Music.Types, Evergreen.V69.Network, Evergreen.V29.Network.Ipv4, Evergreen.V69.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V69.News.Types, Evergreen.V59.Nonempty, Evergreen.V52.NonemptyArray, Evergreen.V59.NonemptyDict, Evergreen.V59.NonemptySet, Evergreen.V59.NonemptyString, Evergreen.V58.Notifications, Evergreen.V59.OneOrGreater, Evergreen.V62.Opus, Evergreen.V64.Opus.Encoder, Evergreen.V69.Paint, Evergreen.V69.Paint.Types, Evergreen.V56.PictureInfo, Evergreen.V69.Reddit.Api, Evergreen.V63.Reddit.CommentId, Evergreen.V69.Reddit.Messages, Evergreen.V63.Reddit.PostId, Evergreen.V66.Rules.AllConstructors, Evergreen.V60.Rules.Ast, Evergreen.V66.Rules.Config, Evergreen.V62.Rules.Halts, Evergreen.V62.Rules.Halts.SizeChange, Evergreen.V66.Rules.Local, Evergreen.V66.Rules.ModuleHeaders, Evergreen.V60.Rules.OnlyOwnUiIds, Evergreen.V66.Rules.Project, Evergreen.V60.Rules.QualifiedImports, Evergreen.V66.Rules.Run, Evergreen.V66.Rules.UnusedCode, Evergreen.V66.Rules.UnusedExports, Evergreen.V64.SavedPictures, Evergreen.V57.SoundVolume, Evergreen.V58.SourceCode, Evergreen.V56.Spreadsheet, Evergreen.V69.Spreadsheet.Types, Evergreen.V66.Sprite, Evergreen.V58.Sprites, Evergreen.V56.StartupSound, Evergreen.V68.Syncthing, Evergreen.V63.Syncthing.DeviceId, Evergreen.V63.Syncthing.FolderId, Evergreen.V56.Syncthing.Protobuf, Evergreen.V67.Syncthing.Protocol, Evergreen.V69.Syncthing.Types, Evergreen.V69.SystemInfo.Types, Evergreen.V66.TextInput, Evergreen.V67.TextInputMultiline, Evergreen.V57.TicTacToe, Evergreen.V69.TicTacToe.Types, Evergreen.V66.TypeCheck, Evergreen.V60.TypeCheck.Changes, Evergreen.V66.TypeCheck.Run, Evergreen.V66.TypeCheck.Saved, Evergreen.V54.Units, Evergreen.V64.VectorEditor, Evergreen.V49.VectorEditor.Fill, Evergreen.V69.VectorEditor.Types, Evergreen.V64.VideoFile.FileId, Evergreen.V64.VideoStream, Evergreen.V61.Vorbis, Evergreen.V63.Weather, Evergreen.V69.Weather.Types, Evergreen.V64.WebViewer.Picture, Evergreen.V69.WebViewer.Types, Evergreen.V56.Wikipedia.Api, Evergreen.V69.Wikipedia.Types, Evergreen.V64.WorldMap, Evergreen.V59.WorldMap.Api, Evergreen.V69.WorldMap.Types, Evergreen.V61.Xm, Evergreen.V69.YouTube.Api, Evergreen.V63.YouTube.Bilibili, Evergreen.V62.YouTube.Subtitles, Evergreen.V69.YouTube.Types, Evergreen.V69.YouTube.Vimeo.
A function of version 70 can still be called as `Evergreen.V70.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Dict
import Evergreen.V52.NonemptyArray
import Evergreen.V59.AtChat.Encryption
import Evergreen.V63.Audio
import Evergreen.V63.AudioFile
import Evergreen.V63.Music
import Evergreen.V64.MediaViewer.Videos
import Evergreen.V64.Streamed
import Evergreen.V64.VideoFile
import Evergreen.V67.MediaViewer
import Evergreen.V67.Ui
import Evergreen.V69.AtChat
import Evergreen.V69.Blogs
import Evergreen.V69.FilePicker
import Evergreen.V69.GameBoy
import Evergreen.V69.Main
import Evergreen.V69.PictureZoom
import Evergreen.V69.Reddit
import Evergreen.V69.Reddit.Types
import Evergreen.V69.Replay
import Evergreen.V69.Replay.Stepper
import Evergreen.V69.Replay.Types
import Evergreen.V69.UiId
import Evergreen.V69.WebViewer
import Evergreen.V69.Wikipedia
import Evergreen.V69.Workers
import Evergreen.V69.YouTube
import Evergreen.V69.YouTube.Player
import Evergreen.V70.AtChat
import Evergreen.V70.Audio
import Evergreen.V70.AudioFile
import Evergreen.V70.AuditLog
import Evergreen.V70.Blogs
import Evergreen.V70.Doom
import Evergreen.V70.FilePicker
import Evergreen.V70.GameBoy
import Evergreen.V70.GoGame
import Evergreen.V70.Main
import Evergreen.V70.MediaViewer
import Evergreen.V70.MediaViewer.Videos
import Evergreen.V70.Music
import Evergreen.V70.PictureZoom
import Evergreen.V70.Reddit
import Evergreen.V70.Reddit.Types
import Evergreen.V70.Replay
import Evergreen.V70.Replay.Stepper
import Evergreen.V70.Replay.Types
import Evergreen.V70.Streamed
import Evergreen.V70.Ui
import Evergreen.V70.UiId
import Evergreen.V70.VideoFile
import Evergreen.V70.WebViewer
import Evergreen.V70.Wikipedia
import Evergreen.V70.Workers
import Evergreen.V70.YouTube
import Evergreen.V70.YouTube.Player
import Interned
import LargeData
import Quantity
import SeqDict


model : Evergreen.V69.Main.Model -> Evergreen.V70.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V69.Main.Model -> Evergreen.V70.Main.Model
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
    , textCursor = Nothing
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
    , webViewer = migrate_WebViewer_Model old.webViewer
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
    , blogs = migrate_Blogs_Model old.blogs
    , reddit = migrate_Reddit_Model old.reddit
    , gameBoy = migrate_GameBoy_Model old.gameBoy
    , worldMap = old.worldMap
    , wikipedia = migrate_Wikipedia_Model old.wikipedia
    , music = migrate_Music_Model old.music
    , spreadsheet = old.spreadsheet
    , syncthing = old.syncthing
    , atChat = migrate_AtChat_Model old.atChat
    , replay = migrate_Replay_Model old.replay
    , msgHistory = old.msgHistory
    , auditLog = Evergreen.V70.AuditLog.empty
    , calendar = old.calendar
    , youTube = migrate_YouTube_Model old.youTube
    , goGame = Evergreen.V70.GoGame.init
    , doom = Evergreen.V70.Doom.init
    , pointerCaptured = False
    }


migrate_AtChat_Model : Evergreen.V69.AtChat.Model -> Evergreen.V70.AtChat.Model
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
    , callSound =
        List.map
            (\w3_r2 -> { startAt = w3_r2.startAt, source = migrate_Audio_Source w3_r2.source })
            old.callSound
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


migrate_Blogs_Model : Evergreen.V69.Blogs.Model -> Evergreen.V70.Blogs.Model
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


migrate_FilePicker_Model : Evergreen.V69.FilePicker.Model -> Evergreen.V70.FilePicker.Model
migrate_FilePicker_Model old =
    Maybe.map (\w3_r2 -> { for = migrate_UiId_App w3_r2.for, tab = w3_r2.tab }) old


migrate_GameBoy_Model : Evergreen.V69.GameBoy.Model -> Evergreen.V70.GameBoy.Model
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


migrate_Main_PowerAction : Evergreen.V69.Main.PowerAction -> Evergreen.V70.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V69.Main.PowerOff ->
            Evergreen.V70.Main.PowerOff

        Evergreen.V69.Main.Restart ->
            Evergreen.V70.Main.Restart


migrate_Main_ScreenCapture : Evergreen.V69.Main.ScreenCapture -> Evergreen.V70.Main.ScreenCapture
migrate_Main_ScreenCapture old =
    case old of
        Evergreen.V69.Main.PrintScreenHeld w3_x0 ->
            Evergreen.V70.Main.PrintScreenHeld
                ((\w3_r1 ->
                    { display = w3_r1.display
                    , screenshot = migrate_Ui_Screenshot w3_r1.screenshot
                    , since = w3_r1.since
                    }
                 )
                    w3_x0
                )

        Evergreen.V69.Main.Recording w3_x0 ->
            Evergreen.V70.Main.Recording
                ((\w3_r1 -> { display = w3_r1.display, recording = migrate_Ui_ScreenRecording w3_r1.recording }) w3_x0)


migrate_MediaViewer_Item : Evergreen.V67.MediaViewer.Item -> Evergreen.V70.MediaViewer.Item
migrate_MediaViewer_Item old =
    case old of
        Evergreen.V67.MediaViewer.Recording w3_x0 ->
            Evergreen.V70.MediaViewer.Recording (LargeData.migrate w3_x0)

        Evergreen.V67.MediaViewer.SavedPicture w3_x0 ->
            Evergreen.V70.MediaViewer.SavedPicture w3_x0

        Evergreen.V67.MediaViewer.Video w3_x0 ->
            Evergreen.V70.MediaViewer.Video (migrate_MediaViewer_Videos_Video w3_x0)


migrate_MediaViewer_Model : Evergreen.V67.MediaViewer.Model -> Evergreen.V70.MediaViewer.Model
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
    , videos = migrate_MediaViewer_Videos_Model old.videos
    }


migrate_Music_Model : Evergreen.V63.Music.Model -> Evergreen.V70.Music.Model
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
    , removing = old.removing
    }


migrate_PictureZoom_Model : Evergreen.V69.PictureZoom.Model -> Evergreen.V70.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_Reddit_Model : Evergreen.V69.Reddit.Model -> Evergreen.V70.Reddit.Model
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


migrate_Replay_Model : Evergreen.V69.Replay.Model -> Evergreen.V70.Replay.Model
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
    , log = Nothing
    }


migrate_Ui_LazyCache : Evergreen.V67.Ui.LazyCache old_id -> Evergreen.V70.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V70.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V67.Ui.Model old_id -> Evergreen.V70.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState = migrate_Ui_UiState migrate_id old.uiState
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_Ui_Source : Evergreen.V67.Ui.Source -> Evergreen.V70.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_UiId_App : Evergreen.V69.UiId.App -> Evergreen.V70.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V69.UiId.AboutApp ->
            Evergreen.V70.UiId.AboutApp

        Evergreen.V69.UiId.NewsApp ->
            Evergreen.V70.UiId.NewsApp

        Evergreen.V69.UiId.HackerNewsApp ->
            Evergreen.V70.UiId.HackerNewsApp

        Evergreen.V69.UiId.EmailApp ->
            Evergreen.V70.UiId.EmailApp

        Evergreen.V69.UiId.WebViewerApp ->
            Evergreen.V70.UiId.WebViewerApp

        Evergreen.V69.UiId.AsciiCollabApp ->
            Evergreen.V70.UiId.AsciiCollabApp

        Evergreen.V69.UiId.CalculatorApp ->
            Evergreen.V70.UiId.CalculatorApp

        Evergreen.V69.UiId.TicTacToeApp ->
            Evergreen.V70.UiId.TicTacToeApp

        Evergreen.V69.UiId.PaintApp ->
            Evergreen.V70.UiId.PaintApp

        Evergreen.V69.UiId.VectorEditorApp ->
            Evergreen.V70.UiId.VectorEditorApp

        Evergreen.V69.UiId.EditorApp ->
            Evergreen.V70.UiId.EditorApp

        Evergreen.V69.UiId.CodeApp ->
            Evergreen.V70.UiId.CodeApp

        Evergreen.V69.UiId.MediaViewerApp ->
            Evergreen.V70.UiId.MediaViewerApp

        Evergreen.V69.UiId.InstallApp ->
            Evergreen.V70.UiId.InstallApp

        Evergreen.V69.UiId.GitApp ->
            Evergreen.V70.UiId.GitApp

        Evergreen.V69.UiId.ModelViewerApp ->
            Evergreen.V70.UiId.ModelViewerApp

        Evergreen.V69.UiId.MidiViewerApp ->
            Evergreen.V70.UiId.MidiViewerApp

        Evergreen.V69.UiId.SystemInfoApp ->
            Evergreen.V70.UiId.SystemInfoApp

        Evergreen.V69.UiId.NetworkApp ->
            Evergreen.V70.UiId.NetworkApp

        Evergreen.V69.UiId.WeatherApp ->
            Evergreen.V70.UiId.WeatherApp

        Evergreen.V69.UiId.ChessApp ->
            Evergreen.V70.UiId.ChessApp

        Evergreen.V69.UiId.BlueskyApp ->
            Evergreen.V70.UiId.BlueskyApp

        Evergreen.V69.UiId.BlogsApp ->
            Evergreen.V70.UiId.BlogsApp

        Evergreen.V69.UiId.RedditApp ->
            Evergreen.V70.UiId.RedditApp

        Evergreen.V69.UiId.GameBoyApp ->
            Evergreen.V70.UiId.GameBoyApp

        Evergreen.V69.UiId.WorldMapApp ->
            Evergreen.V70.UiId.WorldMapApp

        Evergreen.V69.UiId.WikipediaApp ->
            Evergreen.V70.UiId.WikipediaApp

        Evergreen.V69.UiId.MusicApp ->
            Evergreen.V70.UiId.MusicApp

        Evergreen.V69.UiId.SpreadsheetApp ->
            Evergreen.V70.UiId.SpreadsheetApp

        Evergreen.V69.UiId.SyncthingApp ->
            Evergreen.V70.UiId.SyncthingApp

        Evergreen.V69.UiId.AtChatApp ->
            Evergreen.V70.UiId.AtChatApp

        Evergreen.V69.UiId.CalendarApp ->
            Evergreen.V70.UiId.CalendarApp

        Evergreen.V69.UiId.YouTubeApp ->
            Evergreen.V70.UiId.YouTubeApp

        Evergreen.V69.UiId.GoGameApp ->
            Evergreen.V70.UiId.GoGameApp


migrate_UiId_UiId : Evergreen.V69.UiId.UiId -> Evergreen.V70.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V69.UiId.SystemInfo w3_x0 ->
            Evergreen.V70.UiId.SystemInfo w3_x0

        Evergreen.V69.UiId.Editor w3_x0 ->
            Evergreen.V70.UiId.Editor w3_x0

        Evergreen.V69.UiId.Weather w3_x0 ->
            Evergreen.V70.UiId.Weather w3_x0

        Evergreen.V69.UiId.PowerOffButton ->
            Evergreen.V70.UiId.PowerOffButton

        Evergreen.V69.UiId.RestartButton ->
            Evergreen.V70.UiId.RestartButton

        Evergreen.V69.UiId.ConfirmPowerButton ->
            Evergreen.V70.UiId.ConfirmPowerButton

        Evergreen.V69.UiId.CancelPowerButton ->
            Evergreen.V70.UiId.CancelPowerButton

        Evergreen.V69.UiId.RetryJobButton w3_x0 ->
            Evergreen.V70.UiId.RetryJobButton w3_x0

        Evergreen.V69.UiId.StopJobButton w3_x0 ->
            Evergreen.V70.UiId.StopJobButton w3_x0

        Evergreen.V69.UiId.NotificationButton w3_x0 ->
            Evergreen.V70.UiId.NotificationButton w3_x0

        Evergreen.V69.UiId.BrightnessDownButton ->
            Evergreen.V70.UiId.BrightnessDownButton

        Evergreen.V69.UiId.BrightnessUpButton ->
            Evergreen.V70.UiId.BrightnessUpButton

        Evergreen.V69.UiId.VolumeDownButton ->
            Evergreen.V70.UiId.VolumeDownButton

        Evergreen.V69.UiId.VolumeUpButton ->
            Evergreen.V70.UiId.VolumeUpButton

        Evergreen.V69.UiId.MuteButton ->
            Evergreen.V70.UiId.MuteButton

        Evergreen.V69.UiId.TestSoundButton ->
            Evergreen.V70.UiId.TestSoundButton

        Evergreen.V69.UiId.OlderSoundDriverButton ->
            Evergreen.V70.UiId.OlderSoundDriverButton

        Evergreen.V69.UiId.Network w3_x0 ->
            Evergreen.V70.UiId.Network w3_x0

        Evergreen.V69.UiId.Calculator w3_x0 ->
            Evergreen.V70.UiId.Calculator w3_x0

        Evergreen.V69.UiId.TicTacToe w3_x0 ->
            Evergreen.V70.UiId.TicTacToe w3_x0

        Evergreen.V69.UiId.Paint w3_x0 ->
            Evergreen.V70.UiId.Paint w3_x0

        Evergreen.V69.UiId.Code w3_x0 ->
            Evergreen.V70.UiId.Code w3_x0

        Evergreen.V69.UiId.News w3_x0 ->
            Evergreen.V70.UiId.News w3_x0

        Evergreen.V69.UiId.HackerNews w3_x0 ->
            Evergreen.V70.UiId.HackerNews w3_x0

        Evergreen.V69.UiId.AsciiCollab w3_x0 ->
            Evergreen.V70.UiId.AsciiCollab w3_x0

        Evergreen.V69.UiId.Email w3_x0 ->
            Evergreen.V70.UiId.Email w3_x0

        Evergreen.V69.UiId.WebViewer w3_x0 ->
            Evergreen.V70.UiId.WebViewer w3_x0

        Evergreen.V69.UiId.MediaViewer w3_x0 ->
            Evergreen.V70.UiId.MediaViewer w3_x0

        Evergreen.V69.UiId.Install w3_x0 ->
            Evergreen.V70.UiId.Install w3_x0

        Evergreen.V69.UiId.Git w3_x0 ->
            Evergreen.V70.UiId.Git w3_x0

        Evergreen.V69.UiId.ModelViewer w3_x0 ->
            Evergreen.V70.UiId.ModelViewer w3_x0

        Evergreen.V69.UiId.MidiViewer w3_x0 ->
            Evergreen.V70.UiId.MidiViewer w3_x0

        Evergreen.V69.UiId.VectorEditor w3_x0 ->
            Evergreen.V70.UiId.VectorEditor w3_x0

        Evergreen.V69.UiId.Chess w3_x0 ->
            Evergreen.V70.UiId.Chess w3_x0

        Evergreen.V69.UiId.Bluesky w3_x0 ->
            Evergreen.V70.UiId.Bluesky w3_x0

        Evergreen.V69.UiId.Blogs w3_x0 ->
            Evergreen.V70.UiId.Blogs w3_x0

        Evergreen.V69.UiId.Reddit w3_x0 ->
            Evergreen.V70.UiId.Reddit (migrate_Reddit_Types_UiId w3_x0)

        Evergreen.V69.UiId.GameBoy w3_x0 ->
            Evergreen.V70.UiId.GameBoy w3_x0

        Evergreen.V69.UiId.WorldMap w3_x0 ->
            Evergreen.V70.UiId.WorldMap w3_x0

        Evergreen.V69.UiId.Wikipedia w3_x0 ->
            Evergreen.V70.UiId.Wikipedia w3_x0

        Evergreen.V69.UiId.Music w3_x0 ->
            Evergreen.V70.UiId.Music w3_x0

        Evergreen.V69.UiId.Spreadsheet w3_x0 ->
            Evergreen.V70.UiId.Spreadsheet w3_x0

        Evergreen.V69.UiId.Syncthing w3_x0 ->
            Evergreen.V70.UiId.Syncthing w3_x0

        Evergreen.V69.UiId.AtChat w3_x0 ->
            Evergreen.V70.UiId.AtChat w3_x0

        Evergreen.V69.UiId.Replay w3_x0 ->
            Evergreen.V70.UiId.Replay (migrate_Replay_Types_UiId w3_x0)

        Evergreen.V69.UiId.Calendar w3_x0 ->
            Evergreen.V70.UiId.Calendar w3_x0

        Evergreen.V69.UiId.SaveablePicture w3_x0 ->
            Evergreen.V70.UiId.SaveablePicture w3_x0

        Evergreen.V69.UiId.SavePictureButton w3_x0 ->
            Evergreen.V70.UiId.SavePictureButton w3_x0

        Evergreen.V69.UiId.PictureZoomOverlay ->
            Evergreen.V70.UiId.PictureZoomOverlay

        Evergreen.V69.UiId.FilePicker w3_x0 ->
            Evergreen.V70.UiId.FilePicker w3_x0

        Evergreen.V69.UiId.YouTube w3_x0 ->
            Evergreen.V70.UiId.YouTube w3_x0

        Evergreen.V69.UiId.GoGame w3_x0 ->
            Evergreen.V70.UiId.GoGame w3_x0

        Evergreen.V69.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V70.UiId.UiSourceMapLine w3_x0

        Evergreen.V69.UiId.Lazy w3_x0 ->
            Evergreen.V70.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V69.UiId.AppFrame w3_x0 ->
            Evergreen.V70.UiId.AppFrame (migrate_UiId_App w3_x0)

        Evergreen.V69.UiId.AppListOverlay ->
            Evergreen.V70.UiId.AppListOverlay

        Evergreen.V69.UiId.AppListStart w3_x0 ->
            Evergreen.V70.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V69.UiId.AppListPanel ->
            Evergreen.V70.UiId.AppListPanel

        Evergreen.V69.UiId.WindowCloseButton w3_x0 ->
            Evergreen.V70.UiId.WindowCloseButton (migrate_UiId_App w3_x0)

        Evergreen.V69.UiId.WindowMuteButton w3_x0 ->
            Evergreen.V70.UiId.WindowMuteButton (migrate_UiId_App w3_x0)

        Evergreen.V69.UiId.WindowVolumeSlider w3_x0 ->
            Evergreen.V70.UiId.WindowVolumeSlider (migrate_UiId_App w3_x0)

        Evergreen.V69.UiId.AppListChooseKey ->
            Evergreen.V70.UiId.AppListChooseKey

        Evergreen.V69.UiId.AppListText ->
            Evergreen.V70.UiId.AppListText


migrate_WebViewer_Model : Evergreen.V69.WebViewer.Model -> Evergreen.V70.WebViewer.Model
migrate_WebViewer_Model old =
    { mode = migrate_WebViewer_Mode old.mode
    , page = migrate_WebViewer_Page old.page
    , number = old.number
    , back = List.map migrate_WebViewer_Visit old.back
    , forward = List.map migrate_WebViewer_Visit old.forward
    , requestCount = old.requestCount
    }


migrate_Wikipedia_Model : Evergreen.V69.Wikipedia.Model -> Evergreen.V70.Wikipedia.Model
migrate_Wikipedia_Model old =
    { page = migrate_Wikipedia_Page old.page
    , back = List.map migrate_Wikipedia_Page old.back
    , forward = List.map migrate_Wikipedia_Page old.forward
    , requestCount = old.requestCount
    }


migrate_Workers_Job : Evergreen.V69.Workers.Job -> Evergreen.V70.Workers.Job
migrate_Workers_Job old =
    case old of
        Evergreen.V69.Workers.SelfTest w3_x0 ->
            Evergreen.V70.Workers.SelfTest w3_x0

        Evergreen.V69.Workers.TypeCheck w3_x0 ->
            Evergreen.V70.Workers.TypeCheck w3_x0

        Evergreen.V69.Workers.TypeCheckDeclarations w3_x0 ->
            Evergreen.V70.Workers.TypeCheckDeclarations w3_x0

        Evergreen.V69.Workers.TypeCheckRules w3_x0 ->
            Evergreen.V70.Workers.TypeCheckRules w3_x0

        Evergreen.V69.Workers.DecodePicture w3_x0 w3_x1 ->
            Evergreen.V70.Workers.DecodePicture w3_x0 w3_x1

        Evergreen.V69.Workers.StudyPicture w3_x0 ->
            Evergreen.V70.Workers.StudyPicture w3_x0

        Evergreen.V69.Workers.SyncthingList w3_x0 ->
            Evergreen.V70.Workers.SyncthingList w3_x0

        Evergreen.V69.Workers.SyncthingRead w3_x0 w3_x1 ->
            Evergreen.V70.Workers.SyncthingRead w3_x0 w3_x1

        Evergreen.V69.Workers.UnlockPicture w3_x0 w3_x1 w3_x2 ->
            Evergreen.V70.Workers.UnlockPicture w3_x0 w3_x1 w3_x2

        Evergreen.V69.Workers.ShieldFile w3_x0 w3_x1 ->
            Evergreen.V70.Workers.ShieldFile w3_x0 w3_x1

        Evergreen.V69.Workers.WorkOutChessMove w3_x0 ->
            Evergreen.V70.Workers.WorkOutChessMove w3_x0

        Evergreen.V69.Workers.WorkOutGoMove w3_x0 ->
            Evergreen.V70.Workers.WorkOutGoMove w3_x0


migrate_YouTube_Model : Evergreen.V69.YouTube.Model -> Evergreen.V70.YouTube.Model
migrate_YouTube_Model old =
    { visit = migrate_YouTube_Visit old.visit
    , back = List.map migrate_YouTube_Visit old.back
    , forward = List.map migrate_YouTube_Visit old.forward
    , player = Maybe.map migrate_YouTube_Player_Player old.player
    , subscriptions = old.subscriptions
    , feeds = old.feeds
    , feedRequests = old.feedRequests
    , history = List.map migrate_YouTube_Watched old.history
    , filter = old.filter
    , hiddenChannels = old.hiddenChannels
    , nameRequests = old.nameRequests
    , showsOptions = old.showsOptions
    , quality = old.quality
    , fillsWindow = old.fillsWindow
    , showsSubtitles = old.showsSubtitles
    , subtitles = migrate_YouTube_Subtitles old.subtitles
    , pictures = SeqDict.map (\_ -> migrate_YouTube_PictureEntry) old.pictures
    , counter = old.counter
    }


migrate_AtChat_CallVideoId : Evergreen.V69.AtChat.CallVideoId -> Evergreen.V70.AtChat.CallVideoId
migrate_AtChat_CallVideoId old =
    { sender = old.sender
    , source = migrate_AtChat_CallVideoSource old.source
    }


migrate_AtChat_Connection : Evergreen.V69.AtChat.Connection -> Evergreen.V70.AtChat.Connection
migrate_AtChat_Connection old =
    case old of
        Evergreen.V69.AtChat.Disconnected w3_x0 ->
            Evergreen.V70.AtChat.Disconnected w3_x0

        Evergreen.V69.AtChat.WaitingForId ->
            Evergreen.V70.AtChat.WaitingForId

        Evergreen.V69.AtChat.Connecting ->
            Evergreen.V70.AtChat.Connecting

        Evergreen.V69.AtChat.Connected ->
            Evergreen.V70.AtChat.Connected

        Evergreen.V69.AtChat.Outdated w3_x0 ->
            Evergreen.V70.AtChat.Outdated w3_x0


migrate_AtChat_Decrypted : Evergreen.V69.AtChat.Decrypted -> Evergreen.V70.AtChat.Decrypted
migrate_AtChat_Decrypted old =
    SeqDict.fromList
        (List.map
            (\( w3_p1_k, w3_p1_v ) ->
                ( migrate_AtChat_Encryption_EncryptedData w3_p1_k, Maybe.map migrate_AtChat_Content w3_p1_v )
            )
            (SeqDict.toList old)
        )


migrate_AtChat_MicrophoneState : Evergreen.V69.AtChat.MicrophoneState -> Evergreen.V70.AtChat.MicrophoneState
migrate_AtChat_MicrophoneState old =
    case old of
        Evergreen.V69.AtChat.MicrophoneOff w3_x0 ->
            Evergreen.V70.AtChat.MicrophoneOff w3_x0

        Evergreen.V69.AtChat.MicrophoneOn w3_x0 ->
            Evergreen.V70.AtChat.MicrophoneOn w3_x0


migrate_AtChat_PictureState : Evergreen.V69.AtChat.PictureState -> Evergreen.V70.AtChat.PictureState
migrate_AtChat_PictureState old =
    case old of
        Evergreen.V69.AtChat.PictureLoading ->
            Evergreen.V70.AtChat.PictureLoading

        Evergreen.V69.AtChat.PictureLoaded w3_x0 ->
            Evergreen.V70.AtChat.PictureLoaded w3_x0

        Evergreen.V69.AtChat.PictureFailed ->
            Evergreen.V70.AtChat.PictureFailed


migrate_AtChat_State : Evergreen.V69.AtChat.State -> Evergreen.V70.AtChat.State
migrate_AtChat_State old =
    case old of
        Evergreen.V69.AtChat.CheckingLogin ->
            Evergreen.V70.AtChat.CheckingLogin

        Evergreen.V69.AtChat.LoginForm w3_x0 ->
            Evergreen.V70.AtChat.LoginForm (migrate_AtChat_LoginStep w3_x0)

        Evergreen.V69.AtChat.LoggedIn w3_x0 ->
            Evergreen.V70.AtChat.LoggedIn (migrate_AtChat_LoggedInData w3_x0)


migrate_Audio_Source : Evergreen.V63.Audio.Source -> Evergreen.V70.Audio.Source
migrate_Audio_Source old =
    case old of
        Evergreen.V63.Audio.Source w3_x0 ->
            Evergreen.V70.Audio.Source (migrate_Audio_SourceContents w3_x0)


migrate_Blogs_Blog : Evergreen.V69.Blogs.Blog -> Evergreen.V70.Blogs.Blog
migrate_Blogs_Blog old =
    { title = old.title
    , source = old.source
    }


migrate_Blogs_BlogState : Evergreen.V69.Blogs.BlogState -> Evergreen.V70.Blogs.BlogState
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


migrate_Blogs_Page : Evergreen.V69.Blogs.Page -> Evergreen.V70.Blogs.Page
migrate_Blogs_Page old =
    case old of
        Evergreen.V69.Blogs.BlogsPage ->
            Evergreen.V70.Blogs.BlogsPage

        Evergreen.V69.Blogs.SearchPage ->
            Evergreen.V70.Blogs.SearchPage

        Evergreen.V69.Blogs.PostsPage ->
            Evergreen.V70.Blogs.PostsPage

        Evergreen.V69.Blogs.PostPage ->
            Evergreen.V70.Blogs.PostPage


migrate_Blogs_PostState : Evergreen.V69.Blogs.PostState -> Evergreen.V70.Blogs.PostState
migrate_Blogs_PostState old =
    { number = old.number
    , source = old.source
    , key = old.key
    , post = old.post
    , body = migrate_Blogs_BodyState old.body
    , comments = migrate_Blogs_CommentsState old.comments
    }


migrate_Blogs_SearchState : Evergreen.V69.Blogs.SearchState -> Evergreen.V70.Blogs.SearchState
migrate_Blogs_SearchState old =
    { number = old.number
    , query = old.query
    , substack = migrate_Blogs_SearchPart old.substack
    , medium = migrate_Blogs_SearchPart old.medium
    }


migrate_GameBoy_Catalogue : Evergreen.V69.GameBoy.Catalogue -> Evergreen.V70.GameBoy.Catalogue
migrate_GameBoy_Catalogue old =
    case old of
        Evergreen.V69.GameBoy.NotLoaded ->
            Evergreen.V70.GameBoy.NotLoaded

        Evergreen.V69.GameBoy.LoadingPage w3_x0 w3_x1 ->
            Evergreen.V70.GameBoy.LoadingPage w3_x0 w3_x1

        Evergreen.V69.GameBoy.Loaded w3_x0 ->
            Evergreen.V70.GameBoy.Loaded w3_x0

        Evergreen.V69.GameBoy.LoadFailed w3_x0 ->
            Evergreen.V70.GameBoy.LoadFailed w3_x0


migrate_GameBoy_Download : Evergreen.V69.GameBoy.Download -> Evergreen.V70.GameBoy.Download
migrate_GameBoy_Download old =
    { number = old.number
    , title = old.title
    , address = old.address
    }


migrate_GameBoy_Game : Evergreen.V69.GameBoy.Game -> Evergreen.V70.GameBoy.Game
migrate_GameBoy_Game old =
    { title = old.title
    , address = old.address
    , rom = old.rom
    , machine = Maybe.map migrate_GameBoy_Machine old.machine
    , saveStates = SeqDict.map (\_ -> migrate_GameBoy_SaveState) old.saveStates
    }


migrate_GameBoy_Notice : Evergreen.V69.GameBoy.Notice -> Evergreen.V70.GameBoy.Notice
migrate_GameBoy_Notice old =
    case old of
        Evergreen.V69.GameBoy.NoNotice ->
            Evergreen.V70.GameBoy.NoNotice

        Evergreen.V69.GameBoy.Problem w3_x0 ->
            Evergreen.V70.GameBoy.Problem w3_x0

        Evergreen.V69.GameBoy.Downloaded w3_x0 ->
            Evergreen.V70.GameBoy.Downloaded w3_x0


migrate_GameBoy_PictureEntry : Evergreen.V69.GameBoy.PictureEntry -> Evergreen.V70.GameBoy.PictureEntry
migrate_GameBoy_PictureEntry old =
    { number = old.number
    , state = migrate_GameBoy_PictureState old.state
    }


migrate_GameBoy_Playing : Evergreen.V69.GameBoy.Playing -> Evergreen.V70.GameBoy.Playing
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


migrate_GameBoy_Search : Evergreen.V69.GameBoy.Search -> Evergreen.V70.GameBoy.Search
migrate_GameBoy_Search old =
    { title = old.title
    , author = old.author
    }


migrate_Ui_ScreenRecording : Evergreen.V67.Ui.ScreenRecording -> Evergreen.V70.Ui.ScreenRecording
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


migrate_Ui_Screenshot : Evergreen.V67.Ui.Screenshot -> Evergreen.V70.Ui.Screenshot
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


migrate_MediaViewer_Videos_Video : Evergreen.V64.MediaViewer.Videos.Video -> Evergreen.V70.MediaViewer.Videos.Video
migrate_MediaViewer_Videos_Video old =
    { title = old.title
    , url = old.url
    , file = migrate_VideoFile_VideoFile old.file
    }


migrate_MediaViewer_Videos_Model : Evergreen.V64.MediaViewer.Videos.Model -> Evergreen.V70.MediaViewer.Videos.Model
migrate_MediaViewer_Videos_Model old =
    { isOpen = old.isOpen
    , address = old.address
    , downloads = List.map migrate_MediaViewer_Videos_Download old.downloads
    , requests = old.requests
    , error = old.error
    }


migrate_Music_Download : Evergreen.V63.Music.Download -> Evergreen.V70.Music.Download
migrate_Music_Download old =
    { number = old.number
    , title = old.title
    , artist = old.artist
    , licence = old.licence
    , url = old.url
    }


migrate_Music_Playback : Evergreen.V63.Music.Playback -> Evergreen.V70.Music.Playback
migrate_Music_Playback old =
    { from = old.from
    , position = Quantity.unsafe (Quantity.unwrap old.position)
    , since = old.since
    }


migrate_Music_Screen : Evergreen.V63.Music.Screen -> Evergreen.V70.Music.Screen
migrate_Music_Screen old =
    case old of
        Evergreen.V63.Music.LibraryScreen ->
            Evergreen.V70.Music.LibraryScreen

        Evergreen.V63.Music.FindScreen ->
            Evergreen.V70.Music.FindScreen


migrate_Music_Song : Evergreen.V63.Music.Song -> Evergreen.V70.Music.Song
migrate_Music_Song old =
    { id = old.id
    , title = old.title
    , artist = old.artist
    , licence = old.licence
    , url = old.url
    , file = migrate_AudioFile_AudioFile old.file
    }


migrate_PictureZoom_Zoom : Evergreen.V69.PictureZoom.Zoom -> Evergreen.V70.PictureZoom.Zoom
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


migrate_Reddit_Loading : Evergreen.V69.Reddit.Loading -> Evergreen.V70.Reddit.Loading
migrate_Reddit_Loading old =
    case old of
        Evergreen.V69.Reddit.NotLoading ->
            Evergreen.V70.Reddit.NotLoading

        Evergreen.V69.Reddit.Loading w3_x0 ->
            Evergreen.V70.Reddit.Loading w3_x0

        Evergreen.V69.Reddit.LoadFailed w3_x0 ->
            Evergreen.V70.Reddit.LoadFailed w3_x0


migrate_Reddit_OlderMessages : Evergreen.V69.Reddit.OlderMessages -> Evergreen.V70.Reddit.OlderMessages
migrate_Reddit_OlderMessages old =
    { room = old.room
    , loading = migrate_Reddit_Loading old.loading
    }


migrate_Reddit_PictureEntry : Evergreen.V69.Reddit.PictureEntry -> Evergreen.V70.Reddit.PictureEntry
migrate_Reddit_PictureEntry old =
    { number = old.number
    , state = migrate_Reddit_PictureState old.state
    }


migrate_Reddit_Visit : Evergreen.V69.Reddit.Visit -> Evergreen.V70.Reddit.Visit
migrate_Reddit_Visit old =
    { number = old.number
    , screen = old.screen
    , posts = old.posts
    , comments = old.comments
    , folded = old.folded
    , after = old.after
    , waiting = migrate_Reddit_Waiting old.waiting
    , problem = Nothing
    }


migrate_Replay_Stepper_Stepper : Evergreen.V69.Replay.Stepper.Stepper -> Evergreen.V70.Replay.Stepper.Stepper
migrate_Replay_Stepper_Stepper old =
    Evergreen.V70.Replay.Stepper.empty


migrate_Replay_Types_Place : Evergreen.V69.Replay.Types.Place -> Evergreen.V70.Replay.Types.Place
migrate_Replay_Types_Place old =
    case old of
        Evergreen.V69.Replay.Types.CallAt w3_x0 ->
            Evergreen.V70.Replay.Types.CallAt (migrate_Replay_Types_Key w3_x0)

        Evergreen.V69.Replay.Types.InnerCall w3_x0 w3_x1 ->
            Evergreen.V70.Replay.Types.InnerCall (migrate_Replay_Types_Key w3_x0) w3_x1


migrate_Replay_Types_Spot : Evergreen.V69.Replay.Types.Spot -> Evergreen.V70.Replay.Types.Spot
migrate_Replay_Types_Spot old =
    case old of
        Evergreen.V69.Replay.Types.ValueAt w3_x0 ->
            Evergreen.V70.Replay.Types.ValueAt (migrate_Replay_Types_Key w3_x0)

        Evergreen.V69.Replay.Types.FunctionAt w3_x0 w3_x1 ->
            Evergreen.V70.Replay.Types.FunctionAt (migrate_Replay_Types_Key w3_x0) (migrate_Replay_Types_Key w3_x1)


migrate_Replay_Types_Start : Evergreen.V69.Replay.Types.Start -> Evergreen.V70.Replay.Types.Start
migrate_Replay_Types_Start old =
    case old of
        Evergreen.V69.Replay.Types.AtRoot w3_x0 ->
            Evergreen.V70.Replay.Types.AtRoot (migrate_Replay_Types_Root w3_x0)

        Evergreen.V69.Replay.Types.AtFoundCall w3_x0 ->
            Evergreen.V70.Replay.Types.AtFoundCall w3_x0


migrate_Ui_UiState : (old_id -> new_id) -> Evergreen.V67.Ui.UiState old_id -> Evergreen.V70.Ui.UiState new_id
migrate_Ui_UiState migrate_id old =
    case old of
        Evergreen.V67.Ui.UiState w3_x0 ->
            Evergreen.V70.Ui.UiState
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, migrate_Ui_ElementState w3_p1_v ))
                        (SeqDict.toList w3_x0)
                    )
                )


migrate_Reddit_Types_UiId : Evergreen.V69.Reddit.Types.UiId -> Evergreen.V70.Reddit.Types.UiId
migrate_Reddit_Types_UiId old =
    case old of
        Evergreen.V69.Reddit.Types.CookieInput ->
            Evergreen.V70.Reddit.Types.CookieInput

        Evergreen.V69.Reddit.Types.LoginButton ->
            Evergreen.V70.Reddit.Types.LoginButton

        Evergreen.V69.Reddit.Types.LogoutButton ->
            Evergreen.V70.Reddit.Types.LogoutButton

        Evergreen.V69.Reddit.Types.SubredditInput ->
            Evergreen.V70.Reddit.Types.SubredditInput

        Evergreen.V69.Reddit.Types.GoButton ->
            Evergreen.V70.Reddit.Types.GoButton

        Evergreen.V69.Reddit.Types.BackButton ->
            Evergreen.V70.Reddit.Types.BackButton

        Evergreen.V69.Reddit.Types.HomeButton ->
            Evergreen.V70.Reddit.Types.HomeButton

        Evergreen.V69.Reddit.Types.PopularButton ->
            Evergreen.V70.Reddit.Types.PopularButton

        Evergreen.V69.Reddit.Types.RefreshButton ->
            Evergreen.V70.Reddit.Types.RefreshButton

        Evergreen.V69.Reddit.Types.HotButton ->
            Evergreen.V70.Reddit.Types.HotButton

        Evergreen.V69.Reddit.Types.NewButton ->
            Evergreen.V70.Reddit.Types.NewButton

        Evergreen.V69.Reddit.Types.TopButton ->
            Evergreen.V70.Reddit.Types.TopButton

        Evergreen.V69.Reddit.Types.MoreButton ->
            Evergreen.V70.Reddit.Types.MoreButton

        Evergreen.V69.Reddit.Types.MessagesButton ->
            Evergreen.V70.Reddit.Types.MessagesButton

        Evergreen.V69.Reddit.Types.ChatsButton ->
            Evergreen.V70.Reddit.Types.ChatsButton

        Evergreen.V69.Reddit.Types.OldMessagesButton ->
            Evergreen.V70.Reddit.Types.OldMessagesButton

        Evergreen.V69.Reddit.Types.ConversationButton w3_x0 ->
            Evergreen.V70.Reddit.Types.ConversationButton w3_x0

        Evergreen.V69.Reddit.Types.OlderButton ->
            Evergreen.V70.Reddit.Types.OlderButton

        Evergreen.V69.Reddit.Types.PostsViewport w3_x0 ->
            Evergreen.V70.Reddit.Types.PostsViewport w3_x0

        Evergreen.V69.Reddit.Types.TitleButton w3_x0 ->
            Evergreen.V70.Reddit.Types.TitleButton w3_x0

        Evergreen.V69.Reddit.Types.CommentsButton w3_x0 ->
            Evergreen.V70.Reddit.Types.CommentsButton w3_x0

        Evergreen.V69.Reddit.Types.SubredditButton w3_x0 ->
            Evergreen.V70.Reddit.Types.SubredditButton w3_x0

        Evergreen.V69.Reddit.Types.RevealButton w3_x0 ->
            Evergreen.V70.Reddit.Types.RevealButton w3_x0

        Evergreen.V69.Reddit.Types.CommentButton w3_x0 ->
            Evergreen.V70.Reddit.Types.CommentButton w3_x0

        Evergreen.V69.Reddit.Types.RepliesButton w3_x0 ->
            Evergreen.V70.Reddit.Types.RepliesButton w3_x0

        Evergreen.V69.Reddit.Types.PostLink ->
            Evergreen.V70.Reddit.Types.PostLink


migrate_Replay_Types_UiId : Evergreen.V69.Replay.Types.UiId -> Evergreen.V70.Replay.Types.UiId
migrate_Replay_Types_UiId old =
    case old of
        Evergreen.V69.Replay.Types.ModulesTab ->
            Evergreen.V70.Replay.Types.ModulesTab

        Evergreen.V69.Replay.Types.MsgsTab ->
            Evergreen.V70.Replay.Types.MsgsTab

        Evergreen.V69.Replay.Types.MsgsViewport ->
            Evergreen.V70.Replay.Types.MsgsViewport

        Evergreen.V69.Replay.Types.MsgButton w3_x0 ->
            Evergreen.V70.Replay.Types.MsgButton w3_x0

        Evergreen.V69.Replay.Types.ShowRoutineCheckbox ->
            Evergreen.V70.Replay.Types.ShowRoutineCheckbox

        Evergreen.V69.Replay.Types.RecordButton ->
            Evergreen.V70.Replay.Types.RecordButton

        Evergreen.V69.Replay.Types.BackToEditingButton ->
            Evergreen.V70.Replay.Types.BackToEditingButton

        Evergreen.V69.Replay.Types.EditFunctionButton ->
            Evergreen.V70.Replay.Types.EditFunctionButton

        Evergreen.V69.Replay.Types.StartButton w3_x0 ->
            Evergreen.V70.Replay.Types.StartButton (migrate_Replay_Types_Start w3_x0)

        Evergreen.V69.Replay.Types.FoundCallsButton ->
            Evergreen.V70.Replay.Types.FoundCallsButton

        Evergreen.V69.Replay.Types.FoundCallsViewport ->
            Evergreen.V70.Replay.Types.FoundCallsViewport

        Evergreen.V69.Replay.Types.FoundCallButton w3_x0 w3_x1 ->
            Evergreen.V70.Replay.Types.FoundCallButton w3_x0 w3_x1

        Evergreen.V69.Replay.Types.LevelButton w3_x0 ->
            Evergreen.V70.Replay.Types.LevelButton w3_x0

        Evergreen.V69.Replay.Types.CodeViewport ->
            Evergreen.V70.Replay.Types.CodeViewport

        Evergreen.V69.Replay.Types.StackViewport ->
            Evergreen.V70.Replay.Types.StackViewport

        Evergreen.V69.Replay.Types.SpotButton w3_x0 ->
            Evergreen.V70.Replay.Types.SpotButton (migrate_Replay_Types_Spot w3_x0)

        Evergreen.V69.Replay.Types.PlaceButton w3_x0 ->
            Evergreen.V70.Replay.Types.PlaceButton (migrate_Replay_Types_Place w3_x0)

        Evergreen.V69.Replay.Types.ValuesViewport ->
            Evergreen.V70.Replay.Types.ValuesViewport

        Evergreen.V69.Replay.Types.ValueButton w3_x0 ->
            Evergreen.V70.Replay.Types.ValueButton w3_x0


migrate_UiId_LazyKey : Evergreen.V69.UiId.LazyKey -> Evergreen.V70.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V69.UiId.Restored ->
            Evergreen.V70.UiId.Restored


migrate_WebViewer_Mode : Evergreen.V69.WebViewer.Mode -> Evergreen.V70.WebViewer.Mode
migrate_WebViewer_Mode old =
    case old of
        Evergreen.V69.WebViewer.ArticleMode ->
            Evergreen.V70.WebViewer.ArticleMode

        Evergreen.V69.WebViewer.TextMode ->
            Evergreen.V70.WebViewer.TextMode

        Evergreen.V69.WebViewer.HtmlMode ->
            Evergreen.V70.WebViewer.HtmlMode


migrate_WebViewer_Page : Evergreen.V69.WebViewer.Page -> Evergreen.V70.WebViewer.Page
migrate_WebViewer_Page old =
    case old of
        Evergreen.V69.WebViewer.NoPage ->
            Evergreen.V70.WebViewer.NoPage

        Evergreen.V69.WebViewer.Loading w3_x0 ->
            Evergreen.V70.WebViewer.Loading w3_x0

        Evergreen.V69.WebViewer.Loaded w3_x0 ->
            Evergreen.V70.WebViewer.Loaded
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

        Evergreen.V69.WebViewer.SoundPage w3_x0 ->
            Evergreen.V70.WebViewer.SoundPage (migrate_WebViewer_Sound w3_x0)

        Evergreen.V69.WebViewer.Failed w3_x0 ->
            Evergreen.V70.WebViewer.Failed w3_x0

        Evergreen.V69.WebViewer.Forgotten w3_x0 ->
            Evergreen.V70.WebViewer.Forgotten w3_x0


migrate_WebViewer_Visit : Evergreen.V69.WebViewer.Visit -> Evergreen.V70.WebViewer.Visit
migrate_WebViewer_Visit old =
    { number = old.number
    , page = migrate_WebViewer_Page old.page
    }


migrate_Wikipedia_Page : Evergreen.V69.Wikipedia.Page -> Evergreen.V70.Wikipedia.Page
migrate_Wikipedia_Page old =
    { number = old.number
    , address = migrate_Wikipedia_Address old.address
    , state = migrate_Wikipedia_PageState old.state
    }


migrate_YouTube_PictureEntry : Evergreen.V69.YouTube.PictureEntry -> Evergreen.V70.YouTube.PictureEntry
migrate_YouTube_PictureEntry old =
    { number = old.number
    , state = migrate_YouTube_PictureState old.state
    }


migrate_YouTube_Subtitles : Evergreen.V69.YouTube.Subtitles -> Evergreen.V70.YouTube.Subtitles
migrate_YouTube_Subtitles old =
    case old of
        Evergreen.V69.YouTube.NotAsked ->
            Evergreen.V70.YouTube.NotAsked

        Evergreen.V69.YouTube.WaitingForSubtitles w3_x0 ->
            Evergreen.V70.YouTube.WaitingForSubtitles w3_x0

        Evergreen.V69.YouTube.GotSubtitles w3_x0 ->
            Evergreen.V70.YouTube.GotSubtitles w3_x0

        Evergreen.V69.YouTube.SubtitlesFailed w3_x0 ->
            Evergreen.V70.YouTube.SubtitlesFailed w3_x0


migrate_YouTube_Visit : Evergreen.V69.YouTube.Visit -> Evergreen.V70.YouTube.Visit
migrate_YouTube_Visit old =
    { number = old.number
    , page = migrate_YouTube_Page old.page
    , channel = old.channel
    , items = old.items
    , more = old.more
    , waiting = migrate_YouTube_Waiting old.waiting
    , error = old.error
    }


migrate_YouTube_Watched : Evergreen.V69.YouTube.Watched -> Evergreen.V70.YouTube.Watched
migrate_YouTube_Watched old =
    { video = old.video
    , position = old.position
    }


migrate_YouTube_Player_Player : Evergreen.V69.YouTube.Player.Player -> Evergreen.V70.YouTube.Player.Player
migrate_YouTube_Player_Player old =
    case old of
        Evergreen.V69.YouTube.Player.Player w3_x0 ->
            Evergreen.V70.YouTube.Player.Player
                ((\w3_r1 ->
                    { id = w3_r1.id
                    , info = w3_r1.info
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


migrate_AtChat_CallVideoSource : Evergreen.V69.AtChat.CallVideoSource -> Evergreen.V70.AtChat.CallVideoSource
migrate_AtChat_CallVideoSource old =
    case old of
        Evergreen.V69.AtChat.Camera ->
            Evergreen.V70.AtChat.Camera

        Evergreen.V69.AtChat.Screen ->
            Evergreen.V70.AtChat.Screen


migrate_AtChat_Content : Evergreen.V69.AtChat.Content -> Evergreen.V70.AtChat.Content
migrate_AtChat_Content old =
    old


migrate_AtChat_Encryption_EncryptedData :
    Evergreen.V59.AtChat.Encryption.EncryptedData old_a
    -> Evergreen.V59.AtChat.Encryption.EncryptedData new_a
migrate_AtChat_Encryption_EncryptedData old =
    case old of
        Evergreen.V59.AtChat.Encryption.EncryptedData w3_x0 ->
            Evergreen.V59.AtChat.Encryption.EncryptedData w3_x0


migrate_AtChat_LoggedInData : Evergreen.V69.AtChat.LoggedInData -> Evergreen.V70.AtChat.LoggedInData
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


migrate_AtChat_LoginStep : Evergreen.V69.AtChat.LoginStep -> Evergreen.V70.AtChat.LoginStep
migrate_AtChat_LoginStep old =
    case old of
        Evergreen.V69.AtChat.EnterEmail w3_x0 ->
            Evergreen.V70.AtChat.EnterEmail w3_x0

        Evergreen.V69.AtChat.EnterCode w3_x0 w3_x1 ->
            Evergreen.V70.AtChat.EnterCode w3_x0 w3_x1

        Evergreen.V69.AtChat.EnterTwoFactorCode w3_x0 ->
            Evergreen.V70.AtChat.EnterTwoFactorCode w3_x0

        Evergreen.V69.AtChat.EnterName w3_x0 ->
            Evergreen.V70.AtChat.EnterName w3_x0


migrate_Audio_SourceContents : Evergreen.V63.Audio.SourceContents -> Evergreen.V70.Audio.SourceContents
migrate_Audio_SourceContents old =
    case old of
        Evergreen.V63.Audio.Samples w3_x0 ->
            Evergreen.V70.Audio.Samples (migrate_Audio_SourceData w3_x0)

        Evergreen.V63.Audio.File w3_x0 ->
            Evergreen.V70.Audio.File (migrate_AudioFile_AudioFile w3_x0)


migrate_Blogs_ListState : Evergreen.V69.Blogs.ListState -> Evergreen.V70.Blogs.ListState
migrate_Blogs_ListState old =
    case old of
        Evergreen.V69.Blogs.ListLoading ->
            Evergreen.V70.Blogs.ListLoading

        Evergreen.V69.Blogs.ListLoaded ->
            Evergreen.V70.Blogs.ListLoaded

        Evergreen.V69.Blogs.ListFailed w3_x0 ->
            Evergreen.V70.Blogs.ListFailed w3_x0


migrate_Blogs_BodyState : Evergreen.V69.Blogs.BodyState -> Evergreen.V70.Blogs.BodyState
migrate_Blogs_BodyState old =
    case old of
        Evergreen.V69.Blogs.BodyLoading ->
            Evergreen.V70.Blogs.BodyLoading

        Evergreen.V69.Blogs.BodyLoaded w3_x0 ->
            Evergreen.V70.Blogs.BodyLoaded (migrate_Blogs_Content w3_x0)

        Evergreen.V69.Blogs.BodyFailed w3_x0 ->
            Evergreen.V70.Blogs.BodyFailed w3_x0


migrate_Blogs_CommentsState : Evergreen.V69.Blogs.CommentsState -> Evergreen.V70.Blogs.CommentsState
migrate_Blogs_CommentsState old =
    case old of
        Evergreen.V69.Blogs.CommentsLoading ->
            Evergreen.V70.Blogs.CommentsLoading

        Evergreen.V69.Blogs.CommentsLoaded w3_x0 ->
            Evergreen.V70.Blogs.CommentsLoaded w3_x0

        Evergreen.V69.Blogs.CommentsUnavailable w3_x0 ->
            Evergreen.V70.Blogs.CommentsUnavailable w3_x0


migrate_Blogs_SearchPart : Evergreen.V69.Blogs.SearchPart -> Evergreen.V70.Blogs.SearchPart
migrate_Blogs_SearchPart old =
    case old of
        Evergreen.V69.Blogs.SearchLoading ->
            Evergreen.V70.Blogs.SearchLoading

        Evergreen.V69.Blogs.SearchLoaded w3_x0 ->
            Evergreen.V70.Blogs.SearchLoaded w3_x0

        Evergreen.V69.Blogs.SearchFailed w3_x0 ->
            Evergreen.V70.Blogs.SearchFailed w3_x0


migrate_GameBoy_Machine : Evergreen.V69.GameBoy.Machine -> Evergreen.V70.GameBoy.Machine
migrate_GameBoy_Machine old =
    old


migrate_GameBoy_SaveState : Evergreen.V69.GameBoy.SaveState -> Evergreen.V70.GameBoy.SaveState
migrate_GameBoy_SaveState old =
    { machine = migrate_GameBoy_Machine old.machine
    , screen = old.screen
    }


migrate_GameBoy_PictureState : Evergreen.V69.GameBoy.PictureState -> Evergreen.V70.GameBoy.PictureState
migrate_GameBoy_PictureState old =
    case old of
        Evergreen.V69.GameBoy.PictureLoading ->
            Evergreen.V70.GameBoy.PictureLoading

        Evergreen.V69.GameBoy.PictureLoaded w3_x0 ->
            Evergreen.V70.GameBoy.PictureLoaded w3_x0

        Evergreen.V69.GameBoy.PictureFailed ->
            Evergreen.V70.GameBoy.PictureFailed


migrate_GameBoy_Picture : Evergreen.V69.GameBoy.Picture -> Evergreen.V70.GameBoy.Picture
migrate_GameBoy_Picture old =
    { drawn = old.drawn
    , image = old.image
    }


migrate_GameBoy_SoundChunk : Evergreen.V69.GameBoy.SoundChunk -> Evergreen.V70.GameBoy.SoundChunk
migrate_GameBoy_SoundChunk old =
    { startAt = old.startAt
    , source = migrate_Audio_Source old.source
    }


migrate_GameBoy_StateNotice : Evergreen.V69.GameBoy.StateNotice -> Evergreen.V70.GameBoy.StateNotice
migrate_GameBoy_StateNotice old =
    case old of
        Evergreen.V69.GameBoy.NoStateNotice ->
            Evergreen.V70.GameBoy.NoStateNotice

        Evergreen.V69.GameBoy.StateSaved w3_x0 ->
            Evergreen.V70.GameBoy.StateSaved w3_x0

        Evergreen.V69.GameBoy.StateLoaded w3_x0 ->
            Evergreen.V70.GameBoy.StateLoaded w3_x0

        Evergreen.V69.GameBoy.SlotEmpty w3_x0 ->
            Evergreen.V70.GameBoy.SlotEmpty w3_x0


migrate_NonemptyArray_NonemptyArray :
    (old_a -> new_a)
    -> Evergreen.V52.NonemptyArray.NonemptyArray old_a
    -> Evergreen.V52.NonemptyArray.NonemptyArray new_a
migrate_NonemptyArray_NonemptyArray migrate_a old =
    case old of
        Evergreen.V52.NonemptyArray.NonemptyArray w3_x0 w3_x1 ->
            Evergreen.V52.NonemptyArray.NonemptyArray (migrate_a w3_x0) (Array.map migrate_a w3_x1)


migrate_Ui_ElementCompact : Evergreen.V67.Ui.ElementCompact -> Evergreen.V70.Ui.ElementCompact
migrate_Ui_ElementCompact old =
    case old of
        Evergreen.V67.Ui.CompactTextInput w3_x0 ->
            Evergreen.V70.Ui.CompactTextInput w3_x0

        Evergreen.V67.Ui.CompactTextInputMultiline w3_x0 ->
            Evergreen.V70.Ui.CompactTextInputMultiline w3_x0

        Evergreen.V67.Ui.CompactCodeEditor w3_x0 ->
            Evergreen.V70.Ui.CompactCodeEditor w3_x0

        Evergreen.V67.Ui.CompactText w3_x0 ->
            Evergreen.V70.Ui.CompactText w3_x0

        Evergreen.V67.Ui.CompactButton w3_x0 w3_x1 ->
            Evergreen.V70.Ui.CompactButton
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

        Evergreen.V67.Ui.CompactRow w3_x0 w3_x1 ->
            Evergreen.V70.Ui.CompactRow (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V67.Ui.CompactColumn w3_x0 w3_x1 ->
            Evergreen.V70.Ui.CompactColumn (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V67.Ui.CompactSingle w3_x0 w3_x1 ->
            Evergreen.V70.Ui.CompactSingle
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

        Evergreen.V67.Ui.CompactInFront w3_x0 w3_x1 ->
            Evergreen.V70.Ui.CompactInFront
                w3_x0
                (List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Ui_NodeId w3_t2_1 )) w3_x1)

        Evergreen.V67.Ui.CompactQuads w3_x0 ->
            Evergreen.V70.Ui.CompactQuads w3_x0

        Evergreen.V67.Ui.CompactPicture w3_x0 ->
            Evergreen.V70.Ui.CompactPicture
                ((\w3_r1 ->
                    { size = w3_r1.size
                    , scale = { across = 1, down = 1 }

                    {- was Float, is { across : Float, down : Float } -}
                    , image = w3_r1.image
                    , sampling = w3_r1.sampling
                    }
                 )
                    w3_x0
                )

        Evergreen.V67.Ui.CompactEmpty ->
            Evergreen.V70.Ui.CompactEmpty

        Evergreen.V67.Ui.CompactViewport w3_x0 w3_x1 ->
            Evergreen.V70.Ui.CompactViewport
                ((\w3_r1 ->
                    { state = migrate_Ui_ViewportModel w3_r1.state
                    , viewportHeight = Quantity.unsafe (Quantity.unwrap w3_r1.viewportHeight)
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)


migrate_Ui_Frame : Evergreen.V67.Ui.Frame -> Evergreen.V70.Ui.Frame
migrate_Ui_Frame old =
    { time = old.time
    , uiScale = old.uiScale
    , root = migrate_Ui_NodeId old.root
    }


migrate_VideoFile_VideoFile : Evergreen.V64.VideoFile.VideoFile -> Evergreen.V70.VideoFile.VideoFile
migrate_VideoFile_VideoFile old =
    case old of
        Evergreen.V64.VideoFile.VideoFile w3_x0 ->
            Evergreen.V70.VideoFile.VideoFile
                ((\w3_r1 ->
                    { id = w3_r1.id
                    , bytes = w3_r1.bytes
                    , track = w3_r1.track
                    , audio = Maybe.map migrate_AudioFile_AudioFile w3_r1.audio
                    }
                 )
                    w3_x0
                )

        Evergreen.V64.VideoFile.InPieces w3_x0 ->
            Evergreen.V70.VideoFile.InPieces
                ((\w3_r1 ->
                    { id = w3_r1.id
                    , track = w3_r1.track
                    , pieces = w3_r1.pieces
                    , have = Dict.map (\_ -> migrate_VideoFile_Piece) w3_r1.have
                    }
                 )
                    w3_x0
                )

        Evergreen.V64.VideoFile.Live w3_x0 ->
            Evergreen.V70.VideoFile.Live w3_x0


migrate_MediaViewer_Videos_Download :
    Evergreen.V64.MediaViewer.Videos.Download
    -> Evergreen.V70.MediaViewer.Videos.Download
migrate_MediaViewer_Videos_Download old =
    { number = old.number
    , title = old.title
    , url = old.url
    }


migrate_AudioFile_AudioFile : Evergreen.V63.AudioFile.AudioFile -> Evergreen.V70.AudioFile.AudioFile
migrate_AudioFile_AudioFile old =
    case old of
        Evergreen.V63.AudioFile.AudioFile w3_x0 ->
            Evergreen.V70.AudioFile.AudioFile
                ((\w3_r1 -> { id = w3_r1.id, bytes = w3_r1.bytes, format = migrate_AudioFile_Format w3_r1.format })
                    w3_x0
                )


migrate_PictureZoom_Leaving : Evergreen.V69.PictureZoom.Leaving -> Evergreen.V70.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V69.PictureZoom.Placement -> Evergreen.V70.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V69.PictureZoom.State -> Evergreen.V70.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V69.PictureZoom.Fetching w3_x0 ->
            Evergreen.V70.PictureZoom.Fetching w3_x0

        Evergreen.V69.PictureZoom.Decoding w3_x0 ->
            Evergreen.V70.PictureZoom.Decoding w3_x0

        Evergreen.V69.PictureZoom.Shown w3_x0 ->
            Evergreen.V70.PictureZoom.Shown w3_x0

        Evergreen.V69.PictureZoom.Failed ->
            Evergreen.V70.PictureZoom.Failed


migrate_Reddit_PictureState : Evergreen.V69.Reddit.PictureState -> Evergreen.V70.Reddit.PictureState
migrate_Reddit_PictureState old =
    case old of
        Evergreen.V69.Reddit.PictureLoading ->
            Evergreen.V70.Reddit.PictureLoading

        Evergreen.V69.Reddit.PictureLoaded w3_x0 ->
            Evergreen.V70.Reddit.PictureLoaded w3_x0

        Evergreen.V69.Reddit.PictureFailed ->
            Evergreen.V70.Reddit.PictureFailed


migrate_Reddit_Waiting : Evergreen.V69.Reddit.Waiting -> Evergreen.V70.Reddit.Waiting
migrate_Reddit_Waiting old =
    case old of
        Evergreen.V69.Reddit.NotWaiting ->
            Evergreen.V70.Reddit.NotWaiting

        Evergreen.V69.Reddit.WaitingForPosts w3_x0 ->
            Evergreen.V70.Reddit.WaitingForPosts w3_x0

        Evergreen.V69.Reddit.WaitingForMore w3_x0 ->
            Evergreen.V70.Reddit.WaitingForMore w3_x0


migrate_Replay_Types_Key : Evergreen.V69.Replay.Types.Key -> Evergreen.V70.Replay.Types.Key
migrate_Replay_Types_Key old =
    old


migrate_Replay_Types_Root : Evergreen.V69.Replay.Types.Root -> Evergreen.V70.Replay.Types.Root
migrate_Replay_Types_Root old =
    case old of
        Evergreen.V69.Replay.Types.UpdateRoot ->
            Evergreen.V70.Replay.Types.UpdateRoot

        Evergreen.V69.Replay.Types.DrawRoot w3_x0 ->
            Evergreen.V70.Replay.Types.DrawRoot w3_x0


migrate_Ui_ElementState : Evergreen.V67.Ui.ElementState -> Evergreen.V70.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V67.Ui.TextInputState w3_x0 ->
            Evergreen.V70.Ui.TextInputState w3_x0

        Evergreen.V67.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V70.Ui.TextInputMultilineState w3_x0

        Evergreen.V67.Ui.CodeEditorState w3_x0 ->
            Evergreen.V70.Ui.CodeEditorState w3_x0

        Evergreen.V67.Ui.ViewportState w3_x0 ->
            Evergreen.V70.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V67.Ui.ButtonState w3_x0 ->
            Evergreen.V70.Ui.ButtonState (migrate_Ui_ButtonPress w3_x0)


migrate_WebViewer_PageImage : Evergreen.V69.WebViewer.PageImage -> Evergreen.V70.WebViewer.PageImage
migrate_WebViewer_PageImage old =
    { url = old.url
    , alt = old.alt
    , state = migrate_WebViewer_ImageState old.state
    }


migrate_WebViewer_Sound : Evergreen.V69.WebViewer.Sound -> Evergreen.V70.WebViewer.Sound
migrate_WebViewer_Sound old =
    { url = old.url
    , file = migrate_AudioFile_AudioFile old.file
    , position = Quantity.unsafe (Quantity.unwrap old.position)
    , playingSince = old.playingSince
    }


migrate_Wikipedia_Address : Evergreen.V69.Wikipedia.Address -> Evergreen.V70.Wikipedia.Address
migrate_Wikipedia_Address old =
    case old of
        Evergreen.V69.Wikipedia.Home ->
            Evergreen.V70.Wikipedia.Home

        Evergreen.V69.Wikipedia.SearchFor w3_x0 ->
            Evergreen.V70.Wikipedia.SearchFor w3_x0

        Evergreen.V69.Wikipedia.ArticleAt w3_x0 ->
            Evergreen.V70.Wikipedia.ArticleAt w3_x0

        Evergreen.V69.Wikipedia.RandomArticle ->
            Evergreen.V70.Wikipedia.RandomArticle


migrate_Wikipedia_PageState : Evergreen.V69.Wikipedia.PageState -> Evergreen.V70.Wikipedia.PageState
migrate_Wikipedia_PageState old =
    case old of
        Evergreen.V69.Wikipedia.Loading ->
            Evergreen.V70.Wikipedia.Loading

        Evergreen.V69.Wikipedia.Results w3_x0 ->
            Evergreen.V70.Wikipedia.Results w3_x0

        Evergreen.V69.Wikipedia.Article w3_x0 ->
            Evergreen.V70.Wikipedia.Article
                ((\w3_r1 ->
                    { title = w3_r1.title
                    , blocks = w3_r1.blocks
                    , images = Array.map migrate_WebViewer_PageImage w3_r1.images
                    }
                 )
                    w3_x0
                )

        Evergreen.V69.Wikipedia.Failed w3_x0 ->
            Evergreen.V70.Wikipedia.Failed w3_x0

        Evergreen.V69.Wikipedia.Forgotten ->
            Evergreen.V70.Wikipedia.Forgotten


migrate_YouTube_PictureState : Evergreen.V69.YouTube.PictureState -> Evergreen.V70.YouTube.PictureState
migrate_YouTube_PictureState old =
    case old of
        Evergreen.V69.YouTube.PictureLoading ->
            Evergreen.V70.YouTube.PictureLoading

        Evergreen.V69.YouTube.PictureLoaded w3_x0 ->
            Evergreen.V70.YouTube.PictureLoaded w3_x0

        Evergreen.V69.YouTube.PictureFailed ->
            Evergreen.V70.YouTube.PictureFailed


migrate_YouTube_Page : Evergreen.V69.YouTube.Page -> Evergreen.V70.YouTube.Page
migrate_YouTube_Page old =
    case old of
        Evergreen.V69.YouTube.SubscriptionsPage ->
            Evergreen.V70.YouTube.SubscriptionsPage

        Evergreen.V69.YouTube.HistoryPage ->
            Evergreen.V70.YouTube.HistoryPage

        Evergreen.V69.YouTube.ResultsPage w3_x0 ->
            Evergreen.V70.YouTube.ResultsPage w3_x0

        Evergreen.V69.YouTube.BilibiliResultsPage w3_x0 ->
            Evergreen.V70.YouTube.BilibiliResultsPage w3_x0

        Evergreen.V69.YouTube.BilibiliPage ->
            Evergreen.V70.YouTube.BilibiliPage

        Evergreen.V69.YouTube.ChannelPage w3_x0 ->
            Evergreen.V70.YouTube.ChannelPage w3_x0

        Evergreen.V69.YouTube.WatchPage w3_x0 ->
            Evergreen.V70.YouTube.WatchPage w3_x0


migrate_YouTube_Waiting : Evergreen.V69.YouTube.Waiting -> Evergreen.V70.YouTube.Waiting
migrate_YouTube_Waiting old =
    case old of
        Evergreen.V69.YouTube.NotWaiting ->
            Evergreen.V70.YouTube.NotWaiting

        Evergreen.V69.YouTube.WaitingForList w3_x0 ->
            Evergreen.V70.YouTube.WaitingForList w3_x0

        Evergreen.V69.YouTube.WaitingForMore w3_x0 ->
            Evergreen.V70.YouTube.WaitingForMore w3_x0


migrate_YouTube_Player_Asking : Evergreen.V69.YouTube.Player.Asking -> Evergreen.V70.YouTube.Player.Asking
migrate_YouTube_Player_Asking old =
    case old of
        Evergreen.V69.YouTube.Player.AskedNothing ->
            Evergreen.V70.YouTube.Player.AskedNothing

        Evergreen.V69.YouTube.Player.HasVimeoConfig w3_x0 ->
            Evergreen.V70.YouTube.Player.HasVimeoConfig w3_x0

        Evergreen.V69.YouTube.Player.HasBilibiliVisitor w3_x0 ->
            Evergreen.V70.YouTube.Player.HasBilibiliVisitor w3_x0

        Evergreen.V69.YouTube.Player.HasBilibiliDetails w3_x0 ->
            Evergreen.V70.YouTube.Player.HasBilibiliDetails w3_x0


migrate_YouTube_Player_Stage : Evergreen.V69.YouTube.Player.Stage -> Evergreen.V70.YouTube.Player.Stage
migrate_YouTube_Player_Stage old =
    case old of
        Evergreen.V69.YouTube.Player.Starting w3_x0 ->
            Evergreen.V70.YouTube.Player.Starting w3_x0

        Evergreen.V69.YouTube.Player.Started w3_x0 ->
            Evergreen.V70.YouTube.Player.Started (migrate_Streamed_Streamed w3_x0)


migrate_YouTube_Player_Wanted : Evergreen.V69.YouTube.Player.Wanted -> Evergreen.V70.YouTube.Player.Wanted
migrate_YouTube_Player_Wanted old =
    case old of
        Evergreen.V69.YouTube.Player.InfoWanted ->
            Evergreen.V70.YouTube.Player.InfoWanted

        Evergreen.V69.YouTube.Player.StartWanted w3_x0 ->
            Evergreen.V70.YouTube.Player.StartWanted (migrate_Streamed_Track w3_x0)

        Evergreen.V69.YouTube.Player.PieceWanted w3_x0 w3_x1 ->
            Evergreen.V70.YouTube.Player.PieceWanted (migrate_Streamed_Track w3_x0) w3_x1


migrate_AtChat_CallPeers : Evergreen.V69.AtChat.CallPeers -> Evergreen.V70.AtChat.CallPeers
migrate_AtChat_CallPeers old =
    old


migrate_AtChat_Composer : Evergreen.V69.AtChat.Composer -> Evergreen.V70.AtChat.Composer
migrate_AtChat_Composer old =
    { draft = old.draft
    , replyTo = old.replyTo
    , editing = Maybe.map migrate_AtChat_Edit old.editing
    , attachments = SeqDict.map (\_ -> migrate_AtChat_Attachment) old.attachments
    }


migrate_AtChat_ConversationId : Evergreen.V69.AtChat.ConversationId -> Evergreen.V70.AtChat.ConversationId
migrate_AtChat_ConversationId old =
    old


migrate_AtChat_Mention : Evergreen.V69.AtChat.Mention -> Evergreen.V70.AtChat.Mention
migrate_AtChat_Mention old =
    { box = old.box
    , at = old.at
    , trigger = old.trigger
    , query = old.query
    , chosen = old.chosen
    }


migrate_Audio_SourceData : Evergreen.V63.Audio.SourceData -> Evergreen.V70.Audio.SourceData
migrate_Audio_SourceData old =
    { id = old.id
    , sampleRate = old.sampleRate
    , channels = old.channels
    , samples = old.samples
    }


migrate_Blogs_Content : Evergreen.V69.Blogs.Content -> Evergreen.V70.Blogs.Content
migrate_Blogs_Content old =
    { blocks = old.blocks
    , images = Array.map migrate_WebViewer_PageImage old.images
    }


migrate_Ui_ButtonPress : Evergreen.V67.Ui.ButtonPress -> Evergreen.V70.Ui.ButtonPress
migrate_Ui_ButtonPress old =
    { buttonDown = old.buttonDown
    }


migrate_Ui_NodeId : Evergreen.V67.Ui.NodeId -> Evergreen.V70.Ui.NodeId
migrate_Ui_NodeId old =
    old


migrate_Ui_Padding : Evergreen.V67.Ui.Padding -> Evergreen.V70.Ui.Padding
migrate_Ui_Padding old =
    { top = old.top
    , bottom = old.bottom
    , left = old.left
    , right = old.right
    }


migrate_Ui_RowColumn : Evergreen.V67.Ui.RowColumn -> Evergreen.V70.Ui.RowColumn
migrate_Ui_RowColumn old =
    { gap = old.gap
    , cachedSize = old.cachedSize
    }


migrate_Ui_Style : Evergreen.V67.Ui.Style -> Evergreen.V70.Ui.Style
migrate_Ui_Style old =
    case old of
        Evergreen.V67.Ui.NoBorderOrFill ->
            Evergreen.V70.Ui.NoBorderOrFill

        Evergreen.V67.Ui.BorderOnly w3_x0 ->
            Evergreen.V70.Ui.BorderOnly w3_x0

        Evergreen.V67.Ui.FillOnly w3_x0 ->
            Evergreen.V70.Ui.FillOnly w3_x0

        Evergreen.V67.Ui.BorderAndFill w3_x0 ->
            Evergreen.V70.Ui.BorderAndFill w3_x0

        Evergreen.V67.Ui.BorderFillAndDots w3_x0 ->
            Evergreen.V70.Ui.BorderFillAndDots w3_x0


migrate_Ui_ViewportModel : Evergreen.V67.Ui.ViewportModel -> Evergreen.V70.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_VideoFile_Piece : Evergreen.V64.VideoFile.Piece -> Evergreen.V70.VideoFile.Piece
migrate_VideoFile_Piece old =
    { bytes = old.bytes
    , pictures = old.pictures
    }


migrate_AudioFile_Format : Evergreen.V63.AudioFile.Format -> Evergreen.V70.AudioFile.Format
migrate_AudioFile_Format old =
    case old of
        Evergreen.V63.AudioFile.Mp3Format w3_x0 ->
            Evergreen.V70.AudioFile.Mp3Format w3_x0

        Evergreen.V63.AudioFile.AacFormat w3_x0 ->
            Evergreen.V70.AudioFile.AacFormat (migrate_AudioFile_AacTrack w3_x0)

        Evergreen.V63.AudioFile.OggFormat w3_x0 ->
            Evergreen.V70.AudioFile.OggFormat w3_x0

        Evergreen.V63.AudioFile.XmFormat w3_x0 ->
            Evergreen.V70.AudioFile.XmFormat w3_x0

        Evergreen.V63.AudioFile.AacPiecesFormat w3_x0 ->
            Evergreen.V70.AudioFile.AacPiecesFormat (migrate_AudioFile_AacPieces w3_x0)


migrate_WebViewer_ImageState : Evergreen.V69.WebViewer.ImageState -> Evergreen.V70.WebViewer.ImageState
migrate_WebViewer_ImageState old =
    case old of
        Evergreen.V69.WebViewer.ImageLoading ->
            Evergreen.V70.WebViewer.ImageLoading

        Evergreen.V69.WebViewer.ImageLoaded w3_x0 ->
            Evergreen.V70.WebViewer.ImageLoaded (LargeData.migrate w3_x0)

        Evergreen.V69.WebViewer.ImageFailed w3_x0 ->
            Evergreen.V70.WebViewer.ImageFailed w3_x0


migrate_Streamed_Streamed : Evergreen.V64.Streamed.Streamed -> Evergreen.V70.Streamed.Streamed
migrate_Streamed_Streamed old =
    case old of
        Evergreen.V64.Streamed.Streamed w3_x0 ->
            Evergreen.V70.Streamed.Streamed
                ((\w3_r1 ->
                    { video = migrate_VideoFile_VideoFile w3_r1.video, sound = migrate_AudioFile_AudioFile w3_r1.sound }
                 )
                    w3_x0
                )


migrate_Streamed_Track : Evergreen.V64.Streamed.Track -> Evergreen.V70.Streamed.Track
migrate_Streamed_Track old =
    case old of
        Evergreen.V64.Streamed.Pictures ->
            Evergreen.V70.Streamed.Pictures

        Evergreen.V64.Streamed.Sound ->
            Evergreen.V70.Streamed.Sound


migrate_AtChat_Attachment : Evergreen.V69.AtChat.Attachment -> Evergreen.V70.AtChat.Attachment
migrate_AtChat_Attachment old =
    { name = old.name
    , mimeType = old.mimeType
    , size = old.size
    , imageSize = old.imageSize
    , key = old.key
    , upload = old.upload
    , state = migrate_AtChat_UploadState old.state
    }


migrate_AtChat_Edit : Evergreen.V69.AtChat.Edit -> Evergreen.V70.AtChat.Edit
migrate_AtChat_Edit old =
    { number = old.number
    , text = old.text
    }


migrate_AudioFile_AacPieces : Evergreen.V63.AudioFile.AacPieces -> Evergreen.V70.AudioFile.AacPieces
migrate_AudioFile_AacPieces old =
    { info = old.info
    , skip = old.skip
    , samples = old.samples
    , pieces = old.pieces
    , have = Dict.map (\_ -> migrate_AudioFile_AacPiece) old.have
    }


migrate_AudioFile_AacTrack : Evergreen.V63.AudioFile.AacTrack -> Evergreen.V70.AudioFile.AacTrack
migrate_AudioFile_AacTrack old =
    { info = old.info
    , skip = old.skip
    , samples = old.samples
    , frames = old.frames
    , table = old.table
    }


migrate_WebViewer_Picture : Evergreen.V69.WebViewer.Picture -> Evergreen.V70.WebViewer.Picture
migrate_WebViewer_Picture old =
    old


migrate_AtChat_UploadState : Evergreen.V69.AtChat.UploadState -> Evergreen.V70.AtChat.UploadState
migrate_AtChat_UploadState old =
    case old of
        Evergreen.V69.AtChat.Encrypting ->
            Evergreen.V70.AtChat.Encrypting

        Evergreen.V69.AtChat.Uploading ->
            Evergreen.V70.AtChat.Uploading

        Evergreen.V69.AtChat.Uploaded w3_x0 ->
            Evergreen.V70.AtChat.Uploaded w3_x0

        Evergreen.V69.AtChat.UploadFailed w3_x0 ->
            Evergreen.V70.AtChat.UploadFailed w3_x0


migrate_AudioFile_AacPiece : Evergreen.V63.AudioFile.AacPiece -> Evergreen.V70.AudioFile.AacPiece
migrate_AudioFile_AacPiece old =
    { first = old.first
    , bytes = old.bytes
    , frames = old.frames
    }
