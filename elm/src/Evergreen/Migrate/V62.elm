module Evergreen.Migrate.V62 exposing (model)

{-| How a Model saved by version 61 becomes one of version 62 (changed: AtChat.LoggedInData, AtChat.Model, AtChat.Types.UiId, Rules.Config.FromDeclaration, Rules.Config.FromImports, YouTube.Model, YouTube.Types.UiId; new: AtChat.CallPeers, Opus.Decoder, Rules.Halts.Collected, Rules.Halts.SizeChange.Call, Rules.Halts.SizeChange.Change, Rules.Halts.SizeChange.Function, Rules.Halts.SizeChange.Kind, YouTube.Subtitles, YouTube.Subtitles.Subtitle).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V62.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 62 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V59.Aac, Evergreen.V29.About.Types, Evergreen.V60.AppList, Evergreen.V59.AsciiCollab, Evergreen.V59.AsciiCollab.Cursor, Evergreen.V59.AsciiCollab.LocalGrid, Evergreen.V59.AsciiCollab.Types, Evergreen.V59.AtChat.BackendMsgLog, Evergreen.V59.AtChat.Call, Evergreen.V59.AtChat.ChannelDescription, Evergreen.V59.AtChat.ChannelName, Evergreen.V59.AtChat.CssPixels, Evergreen.V59.AtChat.CustomEmoji, Evergreen.V59.AtChat.Discord, Evergreen.V59.AtChat.DiscordUserData, Evergreen.V59.AtChat.DmChannel, Evergreen.V59.AtChat.DmChannelId, Evergreen.V59.AtChat.Drawing, Evergreen.V59.AtChat.Effect.Http, Evergreen.V59.AtChat.Effect.Lamdera, Evergreen.V59.AtChat.Effect.Time, Evergreen.V59.AtChat.Effect.Websocket, Evergreen.V59.AtChat.EmailAddress, Evergreen.V59.AtChat.Embed, Evergreen.V59.AtChat.Emoji, Evergreen.V59.AtChat.Encryption, Evergreen.V59.AtChat.FileName, Evergreen.V59.AtChat.FileStatus, Evergreen.V59.AtChat.Game, Evergreen.V59.AtChat.Go, Evergreen.V59.AtChat.GuildName, Evergreen.V59.AtChat.Id, Evergreen.V59.AtChat.IdArray, Evergreen.V59.AtChat.LinkedAndOtherDiscordUsers, Evergreen.V59.AtChat.Local, Evergreen.V59.AtChat.LocalState, Evergreen.V59.AtChat.Log, Evergreen.V59.AtChat.MembersAndOwner, Evergreen.V59.AtChat.Message, Evergreen.V59.AtChat.MessageArray, Evergreen.V59.AtChat.MuteSettings, Evergreen.V59.AtChat.Pages.Admin, Evergreen.V59.AtChat.Pagination, Evergreen.V59.AtChat.PeerToPeer, Evergreen.V59.AtChat.PersonName, Evergreen.V59.AtChat.Ports, Evergreen.V59.AtChat.Postmark, Evergreen.V59.AtChat.Protocol, Evergreen.V59.AtChat.Range, Evergreen.V59.AtChat.RichText, Evergreen.V59.AtChat.SafeFloat, Evergreen.V59.AtChat.SecretId, Evergreen.V59.AtChat.SessionIdHash, Evergreen.V59.AtChat.SetViewing, Evergreen.V59.AtChat.SheepGame, Evergreen.V59.AtChat.Slack, Evergreen.V59.AtChat.Sticker, Evergreen.V59.AtChat.TextEditor, Evergreen.V59.AtChat.Thread, Evergreen.V59.AtChat.TimeInMinutes, Evergreen.V59.AtChat.ToBackendLog, Evergreen.V59.AtChat.UInt64, Evergreen.V59.AtChat.Url, Evergreen.V59.AtChat.User, Evergreen.V59.AtChat.UserAgent, Evergreen.V59.AtChat.UserColor, Evergreen.V59.AtChat.UserSession, Evergreen.V59.AtChat.VisibleMessages, Evergreen.V59.AtChat.WordSpellingGame, Evergreen.V59.AtChat.X25519, Evergreen.V61.Audio, Evergreen.V61.AudioFile, Evergreen.V61.Blogs, Evergreen.V57.Blogs.Types, Evergreen.V58.Bluesky, Evergreen.V56.Bluesky.Api, Evergreen.V58.Bluesky.Types, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V59.Button, Evergreen.V57.Calculator, Evergreen.V51.Calculator.Types, Evergreen.V61.Calendar, Evergreen.V61.Calendar.ICal, Evergreen.V61.Calendar.Types, Evergreen.V61.Calendar.Zone, Evergreen.V59.Chess, Evergreen.V59.Chess.Api, Evergreen.V59.Chess.Board, Evergreen.V59.Chess.Bot, Evergreen.V59.Chess.Computer, Evergreen.V59.Chess.History, Evergreen.V59.Chess.Rules, Evergreen.V59.Chess.Sounds, Evergreen.V59.Chess.Stream, Evergreen.V59.Chess.Types, Evergreen.V60.Code, Evergreen.V34.Code.Annotate, Evergreen.V60.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V60.Code.Module, Evergreen.V60.Code.Types, Evergreen.V60.Code.Undo, Evergreen.V60.CodeEditor, Evergreen.V60.CodeEditor.Declarations, Evergreen.V60.CodeEditor.Document, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V60.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V60.Compiler.Parse.Declaration, Evergreen.V60.Compiler.Parse.Module, Evergreen.V59.Coord, Evergreen.V29.Data.Map, Evergreen.V61.DebugInfo.Types, Evergreen.V59.Display, Evergreen.V53.Drawing, Evergreen.V51.Editor.Types, Evergreen.V56.Effect, Evergreen.V29.ElmSyntax, Evergreen.V56.Elmboy, Evergreen.V56.Email, Evergreen.V29.Email.Imap, Evergreen.V56.Email.Types, Evergreen.V56.Emoji, Evergreen.V61.FilePicker.Types, Evergreen.V61.GameBoy, Evergreen.V57.GameBoy.Catalogue, Evergreen.V57.GameBoy.Types, Evergreen.V59.Generated.PackageSources, Evergreen.V59.Git.Types, Evergreen.V56.HackerNews, Evergreen.V56.HackerNews.Types, Evergreen.V46.HostMessage, Evergreen.V57.Image, Evergreen.V57.ImageCache, Evergreen.V60.Inspect, Evergreen.V57.Install, Evergreen.V51.Install.Types, Evergreen.V60.Interpreter.Machine, Evergreen.V60.Interpreter.Program, Evergreen.V61.Interpreter.Shims, Evergreen.V60.Interpreter.Syntax, Evergreen.V60.Interpreter.Types, Evergreen.V57.Layout, Evergreen.V61.MediaViewer, Evergreen.V59.MediaViewer.Types, Evergreen.V61.MediaViewer.Videos, Evergreen.V58.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V56.MidiViewer.Types, Evergreen.V57.ModelViewer, Evergreen.V56.ModelViewer.Types, Evergreen.V56.Mp3, Evergreen.V61.Mp4, Evergreen.V61.MsgHistory, Evergreen.V61.Music, Evergreen.V56.Music.Archive, Evergreen.V56.Music.Types, Evergreen.V56.Network, Evergreen.V29.Network.Ipv4, Evergreen.V56.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V56.News.Types, Evergreen.V59.Nonempty, Evergreen.V52.NonemptyArray, Evergreen.V59.NonemptyDict, Evergreen.V59.NonemptySet, Evergreen.V59.NonemptyString, Evergreen.V58.Notifications, Evergreen.V59.OneOrGreater, Evergreen.V60.Paint, Evergreen.V60.Paint.Types, Evergreen.V56.PictureInfo, Evergreen.V57.Reddit, Evergreen.V56.Reddit.Api, Evergreen.V56.Reddit.Types, Evergreen.V61.Replay, Evergreen.V61.Replay.Stepper, Evergreen.V61.Replay.Types, Evergreen.V60.Rules.Ast, Evergreen.V60.Rules.OnlyOwnUiIds, Evergreen.V60.Rules.Project, Evergreen.V60.Rules.QualifiedImports, Evergreen.V57.SavedPictures, Evergreen.V57.SoundVolume, Evergreen.V58.SourceCode, Evergreen.V56.Spreadsheet, Evergreen.V56.Spreadsheet.Types, Evergreen.V59.Sprite, Evergreen.V58.Sprites, Evergreen.V56.StartupSound, Evergreen.V61.Streamed, Evergreen.V56.Syncthing, Evergreen.V56.Syncthing.Protobuf, Evergreen.V56.Syncthing.Protocol, Evergreen.V56.Syncthing.Types, Evergreen.V59.TextInput, Evergreen.V59.TextInputMultiline, Evergreen.V57.TicTacToe, Evergreen.V51.TicTacToe.Types, Evergreen.V60.TypeCheck.Changes, Evergreen.V60.Ui, Evergreen.V54.Units, Evergreen.V60.VectorEditor, Evergreen.V49.VectorEditor.Fill, Evergreen.V60.VectorEditor.Types, Evergreen.V61.VideoFile, Evergreen.V59.VideoStream, Evergreen.V61.Vorbis, Evergreen.V61.Weather, Evergreen.V51.Weather.Types, Evergreen.V61.WebViewer, Evergreen.V57.WebViewer.Picture, Evergreen.V56.WebViewer.Types, Evergreen.V61.Wikipedia, Evergreen.V56.Wikipedia.Api, Evergreen.V56.Wikipedia.Types, Evergreen.V59.WorldMap, Evergreen.V59.WorldMap.Api, Evergreen.V59.WorldMap.Types, Evergreen.V61.Xm, Evergreen.V61.YouTube.Api, Evergreen.V61.YouTube.Player.
A function of version 62 can still be called as `Evergreen.V62.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Dict
import Evergreen.V60.Rules.Config
import Evergreen.V60.Rules.Project
import Evergreen.V60.Rules.Run
import Evergreen.V60.TypeCheck
import Evergreen.V60.TypeCheck.Run
import Evergreen.V60.TypeCheck.Saved
import Evergreen.V60.Ui
import Evergreen.V61.AtChat
import Evergreen.V61.AtChat.Types
import Evergreen.V61.FilePicker
import Evergreen.V61.Main
import Evergreen.V61.PictureZoom
import Evergreen.V61.UiId
import Evergreen.V61.Workers
import Evergreen.V61.YouTube
import Evergreen.V61.YouTube.Types
import Evergreen.V62.AtChat
import Evergreen.V62.AtChat.Types
import Evergreen.V62.FilePicker
import Evergreen.V62.Main
import Evergreen.V62.PictureZoom
import Evergreen.V62.Rules.Config
import Evergreen.V62.Rules.Run
import Evergreen.V62.TypeCheck
import Evergreen.V62.TypeCheck.Run
import Evergreen.V62.TypeCheck.Saved
import Evergreen.V62.UiId
import Evergreen.V62.Workers
import Evergreen.V62.YouTube
import Evergreen.V62.YouTube.Types
import Quantity
import SeqDict


model : Evergreen.V61.Main.Model -> Evergreen.V62.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V61.Main.Model -> Evergreen.V62.Main.Model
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
    , syncthing = old.syncthing
    , atChat = migrate_AtChat_Model old.atChat
    , replay = old.replay
    , msgHistory = old.msgHistory
    , calendar = old.calendar
    , youTube = migrate_YouTube_Model old.youTube
    }


migrate_AtChat_Model : Evergreen.V61.AtChat.Model -> Evergreen.V62.AtChat.Model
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
    , call = Nothing

    {- call is new in version 62 -}
    , lamderaId = Nothing

    {- lamderaId is new in version 62 -}
    , callVoices = SeqDict.empty

    {- callVoices is new in version 62 -}
    , callSound = []

    {- callSound is new in version 62 -}
    }


migrate_FilePicker_Model : Evergreen.V61.FilePicker.Model -> Evergreen.V62.FilePicker.Model
migrate_FilePicker_Model old =
    Maybe.map (\w3_r2 -> { for = migrate_UiId_App w3_r2.for, tab = w3_r2.tab }) old


migrate_Main_PowerAction : Evergreen.V61.Main.PowerAction -> Evergreen.V62.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V61.Main.PowerOff ->
            Evergreen.V62.Main.PowerOff

        Evergreen.V61.Main.Restart ->
            Evergreen.V62.Main.Restart


migrate_Main_ScreenCapture : Evergreen.V61.Main.ScreenCapture -> Evergreen.V62.Main.ScreenCapture
migrate_Main_ScreenCapture old =
    case old of
        Evergreen.V61.Main.PrintScreenHeld w3_x0 ->
            Evergreen.V62.Main.PrintScreenHeld w3_x0

        Evergreen.V61.Main.Recording w3_x0 ->
            Evergreen.V62.Main.Recording w3_x0


migrate_PictureZoom_Model : Evergreen.V61.PictureZoom.Model -> Evergreen.V62.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_TypeCheck_TypeCheckCache : Evergreen.V60.TypeCheck.TypeCheckCache -> Evergreen.V62.TypeCheck.TypeCheckCache
migrate_TypeCheck_TypeCheckCache old =
    Evergreen.V62.TypeCheck.emptyCache


migrate_TypeCheck_Saved_Saved : Evergreen.V60.TypeCheck.Saved.Saved -> Evergreen.V62.TypeCheck.Saved.Saved
migrate_TypeCheck_Saved_Saved old =
    { commit = old.commit
    , modules = migrate_TypeCheck_Saved_Modules old.modules
    , results = Dict.map (\_ -> migrate_TypeCheck_Saved_Check) old.results
    }


migrate_Ui_LazyCache : Evergreen.V60.Ui.LazyCache old_id -> Evergreen.V60.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V60.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V60.Ui.Model old_id -> Evergreen.V60.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState = migrate_Ui_UiState migrate_id old.uiState
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_UiId_App : Evergreen.V61.UiId.App -> Evergreen.V62.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V61.UiId.AboutApp ->
            Evergreen.V62.UiId.AboutApp

        Evergreen.V61.UiId.NewsApp ->
            Evergreen.V62.UiId.NewsApp

        Evergreen.V61.UiId.HackerNewsApp ->
            Evergreen.V62.UiId.HackerNewsApp

        Evergreen.V61.UiId.EmailApp ->
            Evergreen.V62.UiId.EmailApp

        Evergreen.V61.UiId.WebViewerApp ->
            Evergreen.V62.UiId.WebViewerApp

        Evergreen.V61.UiId.AsciiCollabApp ->
            Evergreen.V62.UiId.AsciiCollabApp

        Evergreen.V61.UiId.CalculatorApp ->
            Evergreen.V62.UiId.CalculatorApp

        Evergreen.V61.UiId.TicTacToeApp ->
            Evergreen.V62.UiId.TicTacToeApp

        Evergreen.V61.UiId.PaintApp ->
            Evergreen.V62.UiId.PaintApp

        Evergreen.V61.UiId.VectorEditorApp ->
            Evergreen.V62.UiId.VectorEditorApp

        Evergreen.V61.UiId.EditorApp ->
            Evergreen.V62.UiId.EditorApp

        Evergreen.V61.UiId.CodeApp ->
            Evergreen.V62.UiId.CodeApp

        Evergreen.V61.UiId.MediaViewerApp ->
            Evergreen.V62.UiId.MediaViewerApp

        Evergreen.V61.UiId.InstallApp ->
            Evergreen.V62.UiId.InstallApp

        Evergreen.V61.UiId.GitApp ->
            Evergreen.V62.UiId.GitApp

        Evergreen.V61.UiId.ModelViewerApp ->
            Evergreen.V62.UiId.ModelViewerApp

        Evergreen.V61.UiId.MidiViewerApp ->
            Evergreen.V62.UiId.MidiViewerApp

        Evergreen.V61.UiId.DebugApp ->
            Evergreen.V62.UiId.DebugApp

        Evergreen.V61.UiId.NetworkApp ->
            Evergreen.V62.UiId.NetworkApp

        Evergreen.V61.UiId.WeatherApp ->
            Evergreen.V62.UiId.WeatherApp

        Evergreen.V61.UiId.ChessApp ->
            Evergreen.V62.UiId.ChessApp

        Evergreen.V61.UiId.BlueskyApp ->
            Evergreen.V62.UiId.BlueskyApp

        Evergreen.V61.UiId.BlogsApp ->
            Evergreen.V62.UiId.BlogsApp

        Evergreen.V61.UiId.RedditApp ->
            Evergreen.V62.UiId.RedditApp

        Evergreen.V61.UiId.GameBoyApp ->
            Evergreen.V62.UiId.GameBoyApp

        Evergreen.V61.UiId.WorldMapApp ->
            Evergreen.V62.UiId.WorldMapApp

        Evergreen.V61.UiId.WikipediaApp ->
            Evergreen.V62.UiId.WikipediaApp

        Evergreen.V61.UiId.MusicApp ->
            Evergreen.V62.UiId.MusicApp

        Evergreen.V61.UiId.SpreadsheetApp ->
            Evergreen.V62.UiId.SpreadsheetApp

        Evergreen.V61.UiId.SyncthingApp ->
            Evergreen.V62.UiId.SyncthingApp

        Evergreen.V61.UiId.AtChatApp ->
            Evergreen.V62.UiId.AtChatApp

        Evergreen.V61.UiId.CalendarApp ->
            Evergreen.V62.UiId.CalendarApp

        Evergreen.V61.UiId.YouTubeApp ->
            Evergreen.V62.UiId.YouTubeApp


migrate_UiId_UiId : Evergreen.V61.UiId.UiId -> Evergreen.V62.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V61.UiId.DebugInfo w3_x0 ->
            Evergreen.V62.UiId.DebugInfo w3_x0

        Evergreen.V61.UiId.Editor w3_x0 ->
            Evergreen.V62.UiId.Editor w3_x0

        Evergreen.V61.UiId.Weather w3_x0 ->
            Evergreen.V62.UiId.Weather w3_x0

        Evergreen.V61.UiId.PowerOffButton ->
            Evergreen.V62.UiId.PowerOffButton

        Evergreen.V61.UiId.RestartButton ->
            Evergreen.V62.UiId.RestartButton

        Evergreen.V61.UiId.ConfirmPowerButton ->
            Evergreen.V62.UiId.ConfirmPowerButton

        Evergreen.V61.UiId.CancelPowerButton ->
            Evergreen.V62.UiId.CancelPowerButton

        Evergreen.V61.UiId.RetryJobButton w3_x0 ->
            Evergreen.V62.UiId.RetryJobButton w3_x0

        Evergreen.V61.UiId.StopJobButton w3_x0 ->
            Evergreen.V62.UiId.StopJobButton w3_x0

        Evergreen.V61.UiId.NotificationButton w3_x0 ->
            Evergreen.V62.UiId.NotificationButton w3_x0

        Evergreen.V61.UiId.BrightnessDownButton ->
            Evergreen.V62.UiId.BrightnessDownButton

        Evergreen.V61.UiId.BrightnessUpButton ->
            Evergreen.V62.UiId.BrightnessUpButton

        Evergreen.V61.UiId.VolumeDownButton ->
            Evergreen.V62.UiId.VolumeDownButton

        Evergreen.V61.UiId.VolumeUpButton ->
            Evergreen.V62.UiId.VolumeUpButton

        Evergreen.V61.UiId.MuteButton ->
            Evergreen.V62.UiId.MuteButton

        Evergreen.V61.UiId.TestSoundButton ->
            Evergreen.V62.UiId.TestSoundButton

        Evergreen.V61.UiId.Network w3_x0 ->
            Evergreen.V62.UiId.Network w3_x0

        Evergreen.V61.UiId.Calculator w3_x0 ->
            Evergreen.V62.UiId.Calculator w3_x0

        Evergreen.V61.UiId.TicTacToe w3_x0 ->
            Evergreen.V62.UiId.TicTacToe w3_x0

        Evergreen.V61.UiId.Paint w3_x0 ->
            Evergreen.V62.UiId.Paint w3_x0

        Evergreen.V61.UiId.Code w3_x0 ->
            Evergreen.V62.UiId.Code w3_x0

        Evergreen.V61.UiId.News w3_x0 ->
            Evergreen.V62.UiId.News w3_x0

        Evergreen.V61.UiId.HackerNews w3_x0 ->
            Evergreen.V62.UiId.HackerNews w3_x0

        Evergreen.V61.UiId.AsciiCollab w3_x0 ->
            Evergreen.V62.UiId.AsciiCollab w3_x0

        Evergreen.V61.UiId.Email w3_x0 ->
            Evergreen.V62.UiId.Email w3_x0

        Evergreen.V61.UiId.WebViewer w3_x0 ->
            Evergreen.V62.UiId.WebViewer w3_x0

        Evergreen.V61.UiId.MediaViewer w3_x0 ->
            Evergreen.V62.UiId.MediaViewer w3_x0

        Evergreen.V61.UiId.Install w3_x0 ->
            Evergreen.V62.UiId.Install w3_x0

        Evergreen.V61.UiId.Git w3_x0 ->
            Evergreen.V62.UiId.Git w3_x0

        Evergreen.V61.UiId.ModelViewer w3_x0 ->
            Evergreen.V62.UiId.ModelViewer w3_x0

        Evergreen.V61.UiId.MidiViewer w3_x0 ->
            Evergreen.V62.UiId.MidiViewer w3_x0

        Evergreen.V61.UiId.VectorEditor w3_x0 ->
            Evergreen.V62.UiId.VectorEditor w3_x0

        Evergreen.V61.UiId.Chess w3_x0 ->
            Evergreen.V62.UiId.Chess w3_x0

        Evergreen.V61.UiId.Bluesky w3_x0 ->
            Evergreen.V62.UiId.Bluesky w3_x0

        Evergreen.V61.UiId.Blogs w3_x0 ->
            Evergreen.V62.UiId.Blogs w3_x0

        Evergreen.V61.UiId.Reddit w3_x0 ->
            Evergreen.V62.UiId.Reddit w3_x0

        Evergreen.V61.UiId.GameBoy w3_x0 ->
            Evergreen.V62.UiId.GameBoy w3_x0

        Evergreen.V61.UiId.WorldMap w3_x0 ->
            Evergreen.V62.UiId.WorldMap w3_x0

        Evergreen.V61.UiId.Wikipedia w3_x0 ->
            Evergreen.V62.UiId.Wikipedia w3_x0

        Evergreen.V61.UiId.Music w3_x0 ->
            Evergreen.V62.UiId.Music w3_x0

        Evergreen.V61.UiId.Spreadsheet w3_x0 ->
            Evergreen.V62.UiId.Spreadsheet w3_x0

        Evergreen.V61.UiId.Syncthing w3_x0 ->
            Evergreen.V62.UiId.Syncthing w3_x0

        Evergreen.V61.UiId.AtChat w3_x0 ->
            Evergreen.V62.UiId.AtChat (migrate_AtChat_Types_UiId w3_x0)

        Evergreen.V61.UiId.Replay w3_x0 ->
            Evergreen.V62.UiId.Replay w3_x0

        Evergreen.V61.UiId.Calendar w3_x0 ->
            Evergreen.V62.UiId.Calendar w3_x0

        Evergreen.V61.UiId.SaveablePicture w3_x0 ->
            Evergreen.V62.UiId.SaveablePicture w3_x0

        Evergreen.V61.UiId.SavePictureButton w3_x0 ->
            Evergreen.V62.UiId.SavePictureButton w3_x0

        Evergreen.V61.UiId.PictureZoomOverlay ->
            Evergreen.V62.UiId.PictureZoomOverlay

        Evergreen.V61.UiId.FilePicker w3_x0 ->
            Evergreen.V62.UiId.FilePicker w3_x0

        Evergreen.V61.UiId.YouTube w3_x0 ->
            Evergreen.V62.UiId.YouTube (migrate_YouTube_Types_UiId w3_x0)

        Evergreen.V61.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V62.UiId.UiSourceMapLine w3_x0

        Evergreen.V61.UiId.Lazy w3_x0 ->
            Evergreen.V62.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V61.UiId.AppListOverlay ->
            Evergreen.V62.UiId.AppListOverlay

        Evergreen.V61.UiId.AppListStart w3_x0 ->
            Evergreen.V62.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V61.UiId.AppListChooseKey ->
            Evergreen.V62.UiId.AppListChooseKey

        Evergreen.V61.UiId.AppListText ->
            Evergreen.V62.UiId.AppListText


migrate_Workers_Job : Evergreen.V61.Workers.Job -> Evergreen.V62.Workers.Job
migrate_Workers_Job old =
    case old of
        Evergreen.V61.Workers.SelfTest w3_x0 ->
            Evergreen.V62.Workers.SelfTest w3_x0

        Evergreen.V61.Workers.TypeCheck w3_x0 ->
            Evergreen.V62.Workers.TypeCheck (migrate_TypeCheck_Run_Job w3_x0)

        Evergreen.V61.Workers.TypeCheckDeclarations w3_x0 ->
            Evergreen.V62.Workers.TypeCheckDeclarations (migrate_TypeCheck_Run_DeclarationsJob w3_x0)

        Evergreen.V61.Workers.TypeCheckRules w3_x0 ->
            Evergreen.V62.Workers.TypeCheckRules (migrate_TypeCheck_Run_RulesJob w3_x0)

        Evergreen.V61.Workers.DecodePicture w3_x0 w3_x1 ->
            Evergreen.V62.Workers.DecodePicture w3_x0 w3_x1

        Evergreen.V61.Workers.StudyPicture w3_x0 ->
            Evergreen.V62.Workers.StudyPicture w3_x0

        Evergreen.V61.Workers.UnlockPicture w3_x0 w3_x1 w3_x2 ->
            Evergreen.V62.Workers.UnlockPicture w3_x0 w3_x1 w3_x2

        Evergreen.V61.Workers.ShieldFile w3_x0 w3_x1 ->
            Evergreen.V62.Workers.ShieldFile w3_x0 w3_x1

        Evergreen.V61.Workers.WorkOutChessMove w3_x0 ->
            Evergreen.V62.Workers.WorkOutChessMove w3_x0


migrate_YouTube_Model : Evergreen.V61.YouTube.Model -> Evergreen.V62.YouTube.Model
migrate_YouTube_Model old =
    { visit = migrate_YouTube_Visit old.visit
    , back = List.map migrate_YouTube_Visit old.back
    , forward = List.map migrate_YouTube_Visit old.forward
    , player = old.player
    , subscriptions = old.subscriptions
    , feeds = old.feeds
    , feedRequests = old.feedRequests
    , history = List.map migrate_YouTube_Watched old.history
    , quality = old.quality
    , fillsWindow = old.fillsWindow
    , showsSubtitles = False

    {- showsSubtitles is new in version 62 -}
    , subtitles = Evergreen.V62.YouTube.NotAsked

    {- subtitles is new in version 62 -}
    , pictures = SeqDict.map (\_ -> migrate_YouTube_PictureEntry) old.pictures
    , counter = old.counter
    }


migrate_AtChat_Connection : Evergreen.V61.AtChat.Connection -> Evergreen.V62.AtChat.Connection
migrate_AtChat_Connection old =
    case old of
        Evergreen.V61.AtChat.Disconnected w3_x0 ->
            Evergreen.V62.AtChat.Disconnected w3_x0

        Evergreen.V61.AtChat.WaitingForId ->
            Evergreen.V62.AtChat.WaitingForId

        Evergreen.V61.AtChat.Connecting ->
            Evergreen.V62.AtChat.Connecting

        Evergreen.V61.AtChat.Connected ->
            Evergreen.V62.AtChat.Connected

        Evergreen.V61.AtChat.Outdated w3_x0 ->
            Evergreen.V62.AtChat.Outdated w3_x0


migrate_AtChat_Content : Evergreen.V61.AtChat.Content -> Evergreen.V62.AtChat.Content
migrate_AtChat_Content old =
    old


migrate_AtChat_PictureState : Evergreen.V61.AtChat.PictureState -> Evergreen.V62.AtChat.PictureState
migrate_AtChat_PictureState old =
    case old of
        Evergreen.V61.AtChat.PictureLoading ->
            Evergreen.V62.AtChat.PictureLoading

        Evergreen.V61.AtChat.PictureLoaded w3_x0 ->
            Evergreen.V62.AtChat.PictureLoaded w3_x0

        Evergreen.V61.AtChat.PictureFailed ->
            Evergreen.V62.AtChat.PictureFailed


migrate_AtChat_State : Evergreen.V61.AtChat.State -> Evergreen.V62.AtChat.State
migrate_AtChat_State old =
    case old of
        Evergreen.V61.AtChat.CheckingLogin ->
            Evergreen.V62.AtChat.CheckingLogin

        Evergreen.V61.AtChat.LoginForm w3_x0 ->
            Evergreen.V62.AtChat.LoginForm (migrate_AtChat_LoginStep w3_x0)

        Evergreen.V61.AtChat.LoggedIn w3_x0 ->
            Evergreen.V62.AtChat.LoggedIn (migrate_AtChat_LoggedInData w3_x0)


migrate_PictureZoom_Zoom : Evergreen.V61.PictureZoom.Zoom -> Evergreen.V62.PictureZoom.Zoom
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


migrate_TypeCheck_Saved_Check : Evergreen.V60.TypeCheck.Saved.Check -> Evergreen.V62.TypeCheck.Saved.Check
migrate_TypeCheck_Saved_Check old =
    { revision = old.revision
    , problems = List.map migrate_TypeCheck_Run_Problem old.problems
    , inferred = old.inferred
    , rules = migrate_TypeCheck_Saved_RulesCheck old.rules
    }


migrate_TypeCheck_Saved_Modules : Evergreen.V60.TypeCheck.Saved.Modules -> Evergreen.V62.TypeCheck.Saved.Modules
migrate_TypeCheck_Saved_Modules old =
    { version = old.version
    , stamps = old.stamps
    , modules = Dict.map (\_ -> migrate_TypeCheck_Saved_Module) old.modules
    }


migrate_Ui_UiState : (old_id -> new_id) -> Evergreen.V60.Ui.UiState old_id -> Evergreen.V60.Ui.UiState new_id
migrate_Ui_UiState migrate_id old =
    case old of
        Evergreen.V60.Ui.UiState w3_x0 ->
            Evergreen.V60.Ui.UiState
                (SeqDict.fromList
                    (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, w3_p1_v )) (SeqDict.toList w3_x0))
                )


migrate_AtChat_Types_UiId : Evergreen.V61.AtChat.Types.UiId -> Evergreen.V62.AtChat.Types.UiId
migrate_AtChat_Types_UiId old =
    case old of
        Evergreen.V61.AtChat.Types.EmailInput ->
            Evergreen.V62.AtChat.Types.EmailInput

        Evergreen.V61.AtChat.Types.CodeInput ->
            Evergreen.V62.AtChat.Types.CodeInput

        Evergreen.V61.AtChat.Types.NameInput ->
            Evergreen.V62.AtChat.Types.NameInput

        Evergreen.V61.AtChat.Types.SubmitButton ->
            Evergreen.V62.AtChat.Types.SubmitButton

        Evergreen.V61.AtChat.Types.StartOverButton ->
            Evergreen.V62.AtChat.Types.StartOverButton

        Evergreen.V61.AtChat.Types.ChannelButton w3_x0 w3_x1 ->
            Evergreen.V62.AtChat.Types.ChannelButton w3_x0 w3_x1

        Evergreen.V61.AtChat.Types.DmButton w3_x0 ->
            Evergreen.V62.AtChat.Types.DmButton w3_x0

        Evergreen.V61.AtChat.Types.BackButton ->
            Evergreen.V62.AtChat.Types.BackButton

        Evergreen.V61.AtChat.Types.OlderMessagesButton ->
            Evergreen.V62.AtChat.Types.OlderMessagesButton

        Evergreen.V61.AtChat.Types.MessageInput ->
            Evergreen.V62.AtChat.Types.MessageInput

        Evergreen.V61.AtChat.Types.SendButton ->
            Evergreen.V62.AtChat.Types.SendButton

        Evergreen.V61.AtChat.Types.CancelButton ->
            Evergreen.V62.AtChat.Types.CancelButton

        Evergreen.V61.AtChat.Types.SidebarViewport ->
            Evergreen.V62.AtChat.Types.SidebarViewport

        Evergreen.V61.AtChat.Types.MessagesViewport ->
            Evergreen.V62.AtChat.Types.MessagesViewport

        Evergreen.V61.AtChat.Types.MessageLink ->
            Evergreen.V62.AtChat.Types.MessageLink

        Evergreen.V61.AtChat.Types.MessageButton w3_x0 ->
            Evergreen.V62.AtChat.Types.MessageButton w3_x0

        Evergreen.V61.AtChat.Types.ReplyButton ->
            Evergreen.V62.AtChat.Types.ReplyButton

        Evergreen.V61.AtChat.Types.ThreadButton w3_x0 ->
            Evergreen.V62.AtChat.Types.ThreadButton w3_x0

        Evergreen.V61.AtChat.Types.EditButton ->
            Evergreen.V62.AtChat.Types.EditButton

        Evergreen.V61.AtChat.Types.DeleteButton ->
            Evergreen.V62.AtChat.Types.DeleteButton

        Evergreen.V61.AtChat.Types.QuickReaction w3_x0 ->
            Evergreen.V62.AtChat.Types.QuickReaction w3_x0

        Evergreen.V61.AtChat.Types.ReactionButton w3_x0 w3_x1 ->
            Evergreen.V62.AtChat.Types.ReactionButton w3_x0 w3_x1

        Evergreen.V61.AtChat.Types.PictureButton w3_x0 w3_x1 ->
            Evergreen.V62.AtChat.Types.PictureButton w3_x0 w3_x1

        Evergreen.V61.AtChat.Types.SearchInput ->
            Evergreen.V62.AtChat.Types.SearchInput

        Evergreen.V61.AtChat.Types.ThreadListButton w3_x0 w3_x1 w3_x2 ->
            Evergreen.V62.AtChat.Types.ThreadListButton w3_x0 w3_x1 w3_x2

        Evergreen.V61.AtChat.Types.DmThreadListButton w3_x0 w3_x1 ->
            Evergreen.V62.AtChat.Types.DmThreadListButton w3_x0 w3_x1

        Evergreen.V61.AtChat.Types.PrivateKeyInput ->
            Evergreen.V62.AtChat.Types.PrivateKeyInput

        Evergreen.V61.AtChat.Types.PrivateKeyButton ->
            Evergreen.V62.AtChat.Types.PrivateKeyButton

        Evergreen.V61.AtChat.Types.AcceptE2eeButton ->
            Evergreen.V62.AtChat.Types.AcceptE2eeButton

        Evergreen.V61.AtChat.Types.DeclineE2eeButton ->
            Evergreen.V62.AtChat.Types.DeclineE2eeButton

        Evergreen.V61.AtChat.Types.CancelE2eeButton ->
            Evergreen.V62.AtChat.Types.CancelE2eeButton

        Evergreen.V61.AtChat.Types.RequestE2eeButton ->
            Evergreen.V62.AtChat.Types.RequestE2eeButton

        Evergreen.V61.AtChat.Types.AttachButton ->
            Evergreen.V62.AtChat.Types.AttachButton

        Evergreen.V61.AtChat.Types.RemoveAttachmentButton w3_x0 ->
            Evergreen.V62.AtChat.Types.RemoveAttachmentButton w3_x0


migrate_UiId_LazyKey : Evergreen.V61.UiId.LazyKey -> Evergreen.V62.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V61.UiId.Restored ->
            Evergreen.V62.UiId.Restored


migrate_YouTube_Types_UiId : Evergreen.V61.YouTube.Types.UiId -> Evergreen.V62.YouTube.Types.UiId
migrate_YouTube_Types_UiId old =
    case old of
        Evergreen.V61.YouTube.Types.SearchInput ->
            Evergreen.V62.YouTube.Types.SearchInput

        Evergreen.V61.YouTube.Types.SearchButton ->
            Evergreen.V62.YouTube.Types.SearchButton

        Evergreen.V61.YouTube.Types.BackButton ->
            Evergreen.V62.YouTube.Types.BackButton

        Evergreen.V61.YouTube.Types.ForwardButton ->
            Evergreen.V62.YouTube.Types.ForwardButton

        Evergreen.V61.YouTube.Types.SubscriptionsButton ->
            Evergreen.V62.YouTube.Types.SubscriptionsButton

        Evergreen.V61.YouTube.Types.HistoryButton ->
            Evergreen.V62.YouTube.Types.HistoryButton

        Evergreen.V61.YouTube.Types.RefreshButton ->
            Evergreen.V62.YouTube.Types.RefreshButton

        Evergreen.V61.YouTube.Types.MoreButton ->
            Evergreen.V62.YouTube.Types.MoreButton

        Evergreen.V61.YouTube.Types.PageViewport w3_x0 ->
            Evergreen.V62.YouTube.Types.PageViewport w3_x0

        Evergreen.V61.YouTube.Types.RelatedViewport ->
            Evergreen.V62.YouTube.Types.RelatedViewport

        Evergreen.V61.YouTube.Types.ItemButton w3_x0 ->
            Evergreen.V62.YouTube.Types.ItemButton w3_x0

        Evergreen.V61.YouTube.Types.ItemChannelButton w3_x0 ->
            Evergreen.V62.YouTube.Types.ItemChannelButton w3_x0

        Evergreen.V61.YouTube.Types.ChannelButton w3_x0 ->
            Evergreen.V62.YouTube.Types.ChannelButton w3_x0

        Evergreen.V61.YouTube.Types.SubscribeButton ->
            Evergreen.V62.YouTube.Types.SubscribeButton

        Evergreen.V61.YouTube.Types.ClearHistoryButton ->
            Evergreen.V62.YouTube.Types.ClearHistoryButton

        Evergreen.V61.YouTube.Types.Picture ->
            Evergreen.V62.YouTube.Types.Picture

        Evergreen.V61.YouTube.Types.PlayButton ->
            Evergreen.V62.YouTube.Types.PlayButton

        Evergreen.V61.YouTube.Types.SeekBar ->
            Evergreen.V62.YouTube.Types.SeekBar

        Evergreen.V61.YouTube.Types.WideButton ->
            Evergreen.V62.YouTube.Types.WideButton

        Evergreen.V61.YouTube.Types.QualityButton w3_x0 ->
            Evergreen.V62.YouTube.Types.QualityButton w3_x0

        Evergreen.V61.YouTube.Types.TryAgainButton ->
            Evergreen.V62.YouTube.Types.TryAgainButton

        Evergreen.V61.YouTube.Types.TextLink ->
            Evergreen.V62.YouTube.Types.TextLink


migrate_TypeCheck_Run_DeclarationsJob :
    Evergreen.V60.TypeCheck.Run.DeclarationsJob
    -> Evergreen.V62.TypeCheck.Run.DeclarationsJob
migrate_TypeCheck_Run_DeclarationsJob old =
    { text = old.text
    , imports = old.imports
    , names = old.names
    }


migrate_TypeCheck_Run_Job : Evergreen.V60.TypeCheck.Run.Job -> Evergreen.V62.TypeCheck.Run.Job
migrate_TypeCheck_Run_Job old =
    { text = old.text
    , imports = old.imports
    , fields = old.fields
    }


migrate_TypeCheck_Run_RulesJob : Evergreen.V60.TypeCheck.Run.RulesJob -> Evergreen.V62.TypeCheck.Run.RulesJob
migrate_TypeCheck_Run_RulesJob old =
    { collected = List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Rules_Run_Collected w3_t2_1 )) old.collected
    , shown = old.shown
    }


migrate_YouTube_PictureEntry : Evergreen.V61.YouTube.PictureEntry -> Evergreen.V62.YouTube.PictureEntry
migrate_YouTube_PictureEntry old =
    { number = old.number
    , state = migrate_YouTube_PictureState old.state
    }


migrate_YouTube_Visit : Evergreen.V61.YouTube.Visit -> Evergreen.V62.YouTube.Visit
migrate_YouTube_Visit old =
    { number = old.number
    , page = migrate_YouTube_Page old.page
    , channel = old.channel
    , items = old.items
    , more = old.more
    , waiting = migrate_YouTube_Waiting old.waiting
    , error = old.error
    }


migrate_YouTube_Watched : Evergreen.V61.YouTube.Watched -> Evergreen.V62.YouTube.Watched
migrate_YouTube_Watched old =
    { video = old.video
    , position = old.position
    }


migrate_AtChat_LoggedInData : Evergreen.V61.AtChat.LoggedInData -> Evergreen.V62.AtChat.LoggedInData
migrate_AtChat_LoggedInData old =
    { local = old.local
    , selected = old.selected
    , thread = old.thread
    , selectedMessage = old.selectedMessage
    , composing = migrate_AtChat_Composing old.composing
    , attachments = SeqDict.map (\_ -> migrate_AtChat_Attachment) old.attachments
    , calls = SeqDict.empty

    {- calls is new in version 62 -}
    }


migrate_AtChat_LoginStep : Evergreen.V61.AtChat.LoginStep -> Evergreen.V62.AtChat.LoginStep
migrate_AtChat_LoginStep old =
    case old of
        Evergreen.V61.AtChat.EnterEmail w3_x0 ->
            Evergreen.V62.AtChat.EnterEmail w3_x0

        Evergreen.V61.AtChat.EnterCode w3_x0 w3_x1 ->
            Evergreen.V62.AtChat.EnterCode w3_x0 w3_x1

        Evergreen.V61.AtChat.EnterTwoFactorCode w3_x0 ->
            Evergreen.V62.AtChat.EnterTwoFactorCode w3_x0

        Evergreen.V61.AtChat.EnterName w3_x0 ->
            Evergreen.V62.AtChat.EnterName w3_x0


migrate_PictureZoom_Leaving : Evergreen.V61.PictureZoom.Leaving -> Evergreen.V62.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V61.PictureZoom.Placement -> Evergreen.V62.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V61.PictureZoom.State -> Evergreen.V62.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V61.PictureZoom.Fetching w3_x0 ->
            Evergreen.V62.PictureZoom.Fetching w3_x0

        Evergreen.V61.PictureZoom.Decoding w3_x0 ->
            Evergreen.V62.PictureZoom.Decoding w3_x0

        Evergreen.V61.PictureZoom.Shown w3_x0 ->
            Evergreen.V62.PictureZoom.Shown w3_x0

        Evergreen.V61.PictureZoom.Failed ->
            Evergreen.V62.PictureZoom.Failed


migrate_TypeCheck_Run_Problem : Evergreen.V60.TypeCheck.Run.Problem -> Evergreen.V62.TypeCheck.Run.Problem
migrate_TypeCheck_Run_Problem old =
    { title = old.title
    , startLine = old.startLine
    , startColumn = old.startColumn
    , endLine = old.endLine
    , endColumn = old.endColumn
    , message = old.message
    }


migrate_TypeCheck_Saved_RulesCheck :
    Evergreen.V60.TypeCheck.Saved.RulesCheck
    -> Evergreen.V62.TypeCheck.Saved.RulesCheck
migrate_TypeCheck_Saved_RulesCheck old =
    case old of
        Evergreen.V60.TypeCheck.Saved.RulesWaiting w3_x0 ->
            Evergreen.V62.TypeCheck.Saved.RulesWaiting (migrate_Rules_Run_Collected w3_x0)

        Evergreen.V60.TypeCheck.Saved.RulesDone w3_x0 ->
            Evergreen.V62.TypeCheck.Saved.RulesDone w3_x0


migrate_TypeCheck_Saved_Module : Evergreen.V60.TypeCheck.Saved.Module -> Evergreen.V62.TypeCheck.Saved.Module
migrate_TypeCheck_Saved_Module old =
    { hash = old.hash
    , length = old.length
    , imports = old.imports
    , stamp = old.stamp
    , interface = old.interface
    , aliases = old.aliases
    , collected = Maybe.map migrate_Rules_Run_Collected old.collected
    , problems = List.map migrate_TypeCheck_Run_Problem old.problems
    }


migrate_Rules_Run_Collected : Evergreen.V60.Rules.Run.Collected -> Evergreen.V62.Rules.Run.Collected
migrate_Rules_Run_Collected old =
    migrate_Rules_Project_Collected migrate_Rules_Config_FromImports migrate_Rules_Config_FromDeclaration old


migrate_YouTube_PictureState : Evergreen.V61.YouTube.PictureState -> Evergreen.V62.YouTube.PictureState
migrate_YouTube_PictureState old =
    case old of
        Evergreen.V61.YouTube.PictureLoading ->
            Evergreen.V62.YouTube.PictureLoading

        Evergreen.V61.YouTube.PictureLoaded w3_x0 ->
            Evergreen.V62.YouTube.PictureLoaded w3_x0

        Evergreen.V61.YouTube.PictureFailed ->
            Evergreen.V62.YouTube.PictureFailed


migrate_YouTube_Page : Evergreen.V61.YouTube.Page -> Evergreen.V62.YouTube.Page
migrate_YouTube_Page old =
    case old of
        Evergreen.V61.YouTube.SubscriptionsPage ->
            Evergreen.V62.YouTube.SubscriptionsPage

        Evergreen.V61.YouTube.HistoryPage ->
            Evergreen.V62.YouTube.HistoryPage

        Evergreen.V61.YouTube.ResultsPage w3_x0 ->
            Evergreen.V62.YouTube.ResultsPage w3_x0

        Evergreen.V61.YouTube.ChannelPage w3_x0 ->
            Evergreen.V62.YouTube.ChannelPage w3_x0

        Evergreen.V61.YouTube.WatchPage w3_x0 ->
            Evergreen.V62.YouTube.WatchPage w3_x0


migrate_YouTube_Waiting : Evergreen.V61.YouTube.Waiting -> Evergreen.V62.YouTube.Waiting
migrate_YouTube_Waiting old =
    case old of
        Evergreen.V61.YouTube.NotWaiting ->
            Evergreen.V62.YouTube.NotWaiting

        Evergreen.V61.YouTube.WaitingForList w3_x0 ->
            Evergreen.V62.YouTube.WaitingForList w3_x0

        Evergreen.V61.YouTube.WaitingForMore w3_x0 ->
            Evergreen.V62.YouTube.WaitingForMore w3_x0


migrate_AtChat_Attachment : Evergreen.V61.AtChat.Attachment -> Evergreen.V62.AtChat.Attachment
migrate_AtChat_Attachment old =
    { name = old.name
    , mimeType = old.mimeType
    , size = old.size
    , imageSize = old.imageSize
    , key = old.key
    , upload = old.upload
    , state = migrate_AtChat_UploadState old.state
    }


migrate_AtChat_Composing : Evergreen.V61.AtChat.Composing -> Evergreen.V62.AtChat.Composing
migrate_AtChat_Composing old =
    case old of
        Evergreen.V61.AtChat.NewMessage ->
            Evergreen.V62.AtChat.NewMessage

        Evergreen.V61.AtChat.ReplyingTo w3_x0 ->
            Evergreen.V62.AtChat.ReplyingTo w3_x0

        Evergreen.V61.AtChat.Editing w3_x0 ->
            Evergreen.V62.AtChat.Editing w3_x0

        Evergreen.V61.AtChat.ConfirmingDelete w3_x0 ->
            Evergreen.V62.AtChat.ConfirmingDelete w3_x0


migrate_Rules_Config_FromDeclaration :
    Evergreen.V60.Rules.Config.FromDeclaration
    -> Evergreen.V62.Rules.Config.FromDeclaration
migrate_Rules_Config_FromDeclaration old =
    case old of
        Evergreen.V60.Rules.Config.OnlyOwnUiIds w3_x0 ->
            Evergreen.V62.Rules.Config.OnlyOwnUiIds w3_x0

        Evergreen.V60.Rules.Config.QualifiedImports w3_x0 ->
            Evergreen.V62.Rules.Config.QualifiedImports w3_x0


migrate_Rules_Config_FromImports : Evergreen.V60.Rules.Config.FromImports -> Evergreen.V62.Rules.Config.FromImports
migrate_Rules_Config_FromImports old =
    case old of
        Evergreen.V60.Rules.Config.OnlyOwnUiIdsImports ->
            Evergreen.V62.Rules.Config.OnlyOwnUiIdsImports

        Evergreen.V60.Rules.Config.QualifiedImportsImports w3_x0 ->
            Evergreen.V62.Rules.Config.QualifiedImportsImports w3_x0


migrate_Rules_Project_Collected :
    (old_imports -> new_imports)
    -> (old_declaration -> new_declaration)
    -> Evergreen.V60.Rules.Project.Collected old_imports old_declaration
    -> Evergreen.V60.Rules.Project.Collected new_imports new_declaration
migrate_Rules_Project_Collected migrate_imports migrate_declaration old =
    { imports = List.map (Maybe.map migrate_imports) old.imports
    , declarations =
        List.map
            (\w3_r2 ->
                { name = w3_r2.name, moved = w3_r2.moved, found = List.map (Maybe.map migrate_declaration) w3_r2.found }
            )
            old.declarations
    }


migrate_AtChat_UploadState : Evergreen.V61.AtChat.UploadState -> Evergreen.V62.AtChat.UploadState
migrate_AtChat_UploadState old =
    case old of
        Evergreen.V61.AtChat.Encrypting ->
            Evergreen.V62.AtChat.Encrypting

        Evergreen.V61.AtChat.Uploading ->
            Evergreen.V62.AtChat.Uploading

        Evergreen.V61.AtChat.Uploaded w3_x0 ->
            Evergreen.V62.AtChat.Uploaded w3_x0

        Evergreen.V61.AtChat.UploadFailed w3_x0 ->
            Evergreen.V62.AtChat.UploadFailed w3_x0
