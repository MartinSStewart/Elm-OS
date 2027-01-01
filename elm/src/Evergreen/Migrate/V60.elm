module Evergreen.Migrate.V60 exposing (migrate_Ui_ScreenRecording, model)

{-| How a Model saved by version 59 becomes one of version 60 (changed: Code.Types.ActionsStep, Code.Types.UiId, Main.Model, Replay.Model, Replay.Types.Place, Replay.Types.UiId, UiId.UiId, Workers.Job; new: AppList.Chooser, AppList.Shortcut, Replay.Types.Root, TypeCheck.Run.DeclarationsJob).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V60.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 60 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V59.Aac, Evergreen.V29.About.Types, Evergreen.V59.AsciiCollab, Evergreen.V59.AsciiCollab.Cursor, Evergreen.V59.AsciiCollab.LocalGrid, Evergreen.V59.AsciiCollab.Types, Evergreen.V59.AtChat, Evergreen.V59.AtChat.BackendMsgLog, Evergreen.V59.AtChat.Call, Evergreen.V59.AtChat.ChannelDescription, Evergreen.V59.AtChat.ChannelName, Evergreen.V59.AtChat.CssPixels, Evergreen.V59.AtChat.CustomEmoji, Evergreen.V59.AtChat.Discord, Evergreen.V59.AtChat.DiscordUserData, Evergreen.V59.AtChat.DmChannel, Evergreen.V59.AtChat.DmChannelId, Evergreen.V59.AtChat.Drawing, Evergreen.V59.AtChat.Effect.Http, Evergreen.V59.AtChat.Effect.Lamdera, Evergreen.V59.AtChat.Effect.Time, Evergreen.V59.AtChat.Effect.Websocket, Evergreen.V59.AtChat.EmailAddress, Evergreen.V59.AtChat.Embed, Evergreen.V59.AtChat.Emoji, Evergreen.V59.AtChat.Encryption, Evergreen.V59.AtChat.FileName, Evergreen.V59.AtChat.FileStatus, Evergreen.V59.AtChat.Game, Evergreen.V59.AtChat.Go, Evergreen.V59.AtChat.GuildName, Evergreen.V59.AtChat.Id, Evergreen.V59.AtChat.IdArray, Evergreen.V59.AtChat.LinkedAndOtherDiscordUsers, Evergreen.V59.AtChat.Local, Evergreen.V59.AtChat.LocalState, Evergreen.V59.AtChat.Log, Evergreen.V59.AtChat.MembersAndOwner, Evergreen.V59.AtChat.Message, Evergreen.V59.AtChat.MessageArray, Evergreen.V59.AtChat.MuteSettings, Evergreen.V59.AtChat.Pages.Admin, Evergreen.V59.AtChat.Pagination, Evergreen.V59.AtChat.PeerToPeer, Evergreen.V59.AtChat.PersonName, Evergreen.V59.AtChat.Ports, Evergreen.V59.AtChat.Postmark, Evergreen.V59.AtChat.Protocol, Evergreen.V59.AtChat.Range, Evergreen.V59.AtChat.RichText, Evergreen.V59.AtChat.SafeFloat, Evergreen.V59.AtChat.SecretId, Evergreen.V59.AtChat.SessionIdHash, Evergreen.V59.AtChat.SetViewing, Evergreen.V59.AtChat.SheepGame, Evergreen.V59.AtChat.Slack, Evergreen.V59.AtChat.Sticker, Evergreen.V59.AtChat.TextEditor, Evergreen.V59.AtChat.Thread, Evergreen.V59.AtChat.TimeInMinutes, Evergreen.V59.AtChat.ToBackendLog, Evergreen.V59.AtChat.Types, Evergreen.V59.AtChat.UInt64, Evergreen.V59.AtChat.Url, Evergreen.V59.AtChat.User, Evergreen.V59.AtChat.UserAgent, Evergreen.V59.AtChat.UserColor, Evergreen.V59.AtChat.UserSession, Evergreen.V59.AtChat.VisibleMessages, Evergreen.V59.AtChat.WordSpellingGame, Evergreen.V59.AtChat.X25519, Evergreen.V59.Audio, Evergreen.V59.AudioFile, Evergreen.V59.Blogs, Evergreen.V57.Blogs.Types, Evergreen.V58.Bluesky, Evergreen.V56.Bluesky.Api, Evergreen.V58.Bluesky.Types, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V58.BuildInfo, Evergreen.V59.Button, Evergreen.V57.Calculator, Evergreen.V51.Calculator.Types, Evergreen.V59.Chess, Evergreen.V59.Chess.Api, Evergreen.V59.Chess.Board, Evergreen.V59.Chess.Bot, Evergreen.V59.Chess.Computer, Evergreen.V59.Chess.History, Evergreen.V59.Chess.Rules, Evergreen.V59.Chess.Sounds, Evergreen.V59.Chess.Stream, Evergreen.V59.Chess.Types, Evergreen.V34.Code.Annotate, Evergreen.V58.Code.GitHub, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V59.CodeEditor, Evergreen.V56.CodeEditor.Declarations, Evergreen.V59.CodeEditor.Document, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V54.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V54.Compiler.Parse.Declaration, Evergreen.V59.Coord, Evergreen.V29.Data.Map, Evergreen.V57.DebugInfo.Types, Evergreen.V59.Display, Evergreen.V53.Drawing, Evergreen.V51.Editor.Types, Evergreen.V56.Effect, Evergreen.V29.ElmSyntax, Evergreen.V56.Elmboy, Evergreen.V56.Email, Evergreen.V29.Email.Imap, Evergreen.V56.Email.Types, Evergreen.V56.Emoji, Evergreen.V59.GameBoy, Evergreen.V57.GameBoy.Catalogue, Evergreen.V57.GameBoy.Types, Evergreen.V59.Generated.PackageSources, Evergreen.V59.Git.Types, Evergreen.V56.HackerNews, Evergreen.V56.HackerNews.Types, Evergreen.V46.HostMessage, Evergreen.V57.Image, Evergreen.V57.ImageCache, Evergreen.V57.Install, Evergreen.V51.Install.Types, Evergreen.V59.Interpreter.Shims, Evergreen.V59.Interpreter.Syntax, Evergreen.V57.Layout, Evergreen.V59.MediaViewer, Evergreen.V59.MediaViewer.Types, Evergreen.V59.MediaViewer.Videos, Evergreen.V58.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V56.MidiViewer.Types, Evergreen.V57.ModelViewer, Evergreen.V56.ModelViewer.Types, Evergreen.V56.Mp3, Evergreen.V59.Mp4, Evergreen.V59.Music, Evergreen.V56.Music.Archive, Evergreen.V56.Music.Types, Evergreen.V56.Network, Evergreen.V29.Network.Ipv4, Evergreen.V56.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V56.News.Types, Evergreen.V59.Nonempty, Evergreen.V52.NonemptyArray, Evergreen.V59.NonemptyDict, Evergreen.V59.NonemptySet, Evergreen.V59.NonemptyString, Evergreen.V58.Notifications, Evergreen.V59.OneOrGreater, Evergreen.V58.Paint, Evergreen.V58.Paint.ColorSpace, Evergreen.V58.Paint.Types, Evergreen.V56.PictureInfo, Evergreen.V57.Reddit, Evergreen.V56.Reddit.Api, Evergreen.V56.Reddit.Types, Evergreen.V57.SavedPictures, Evergreen.V57.SoundVolume, Evergreen.V58.SourceCode, Evergreen.V56.Spreadsheet, Evergreen.V56.Spreadsheet.Types, Evergreen.V59.Sprite, Evergreen.V58.Sprites, Evergreen.V56.StartupSound, Evergreen.V56.Syncthing, Evergreen.V56.Syncthing.Protobuf, Evergreen.V56.Syncthing.Protocol, Evergreen.V56.Syncthing.Types, Evergreen.V59.TextInput, Evergreen.V59.TextInputMultiline, Evergreen.V57.TicTacToe, Evergreen.V51.TicTacToe.Types, Evergreen.V59.Ui, Evergreen.V54.Units, Evergreen.V57.VectorEditor, Evergreen.V49.VectorEditor.Fill, Evergreen.V55.VectorEditor.Types, Evergreen.V59.VideoFile, Evergreen.V59.VideoStream, Evergreen.V56.Weather, Evergreen.V51.Weather.Types, Evergreen.V59.WebViewer, Evergreen.V57.WebViewer.Picture, Evergreen.V56.WebViewer.Types, Evergreen.V59.Wikipedia, Evergreen.V56.Wikipedia.Api, Evergreen.V56.Wikipedia.Types, Evergreen.V59.WorldMap, Evergreen.V59.WorldMap.Api, Evergreen.V59.WorldMap.Types.
A function of version 60 can still be called as `Evergreen.V60.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Evergreen.V52.NonemptyArray
import Evergreen.V55.VectorEditor.Types
import Evergreen.V56.CodeEditor.Declarations
import Evergreen.V57.VectorEditor
import Evergreen.V58.Paint
import Evergreen.V58.Paint.Types
import Evergreen.V59.Code
import Evergreen.V59.Code.Types
import Evergreen.V59.CodeEditor
import Evergreen.V59.CodeEditor.Document
import Evergreen.V59.Coord
import Evergreen.V59.Main
import Evergreen.V59.MediaViewer
import Evergreen.V59.MsgHistory
import Evergreen.V59.PictureZoom
import Evergreen.V59.Replay
import Evergreen.V59.Replay.Stepper
import Evergreen.V59.Replay.Types
import Evergreen.V59.Sprite
import Evergreen.V59.TypeCheck
import Evergreen.V59.TypeCheck.Run
import Evergreen.V59.Ui
import Evergreen.V59.UiId
import Evergreen.V59.Workers
import Evergreen.V60.AppList
import Evergreen.V60.Code
import Evergreen.V60.Code.Types
import Evergreen.V60.CodeEditor
import Evergreen.V60.CodeEditor.Declarations
import Evergreen.V60.CodeEditor.Document
import Evergreen.V60.Main
import Evergreen.V60.MediaViewer
import Evergreen.V60.MsgHistory
import Evergreen.V60.Paint
import Evergreen.V60.Paint.Types
import Evergreen.V60.PictureZoom
import Evergreen.V60.Replay
import Evergreen.V60.Replay.Stepper
import Evergreen.V60.Replay.Types
import Evergreen.V60.TypeCheck
import Evergreen.V60.TypeCheck.Run
import Evergreen.V60.Ui
import Evergreen.V60.UiId
import Evergreen.V60.VectorEditor
import Evergreen.V60.VectorEditor.Types
import Evergreen.V60.Workers
import Interned
import LargeData
import Quantity
import SeqDict


model : Evergreen.V59.Main.Model -> Evergreen.V60.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V59.Main.Model -> Evergreen.V60.Main.Model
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
    , typeCheckSaved = Nothing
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
    , paint = migrate_Paint_Model old.paint
    , vectorEditor = migrate_VectorEditor_Model old.vectorEditor
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , code = migrate_Code_Model old.code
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
    , media = List.map migrate_MediaViewer_Item old.media
    , savedPictures = old.savedPictures
    , pictureZoom = migrate_PictureZoom_Model old.pictureZoom
    , testFacts = old.testFacts
    , testSoundAt = old.testSoundAt
    , startupSound = old.startupSound
    , asyncJobs = SeqDict.map (\_ -> migrate_Workers_Job) old.asyncJobs
    , outOfMemory = old.outOfMemory
    , memoryLow = old.memoryLow
    , storage = old.storage
    , showAppList = old.showAppList
    , appListShortcut = Evergreen.V60.AppList.shortcutInit

    {- appListShortcut is new in version 60 -}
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
    , atChat = old.atChat
    , replay = migrate_Replay_Model old.replay
    , msgHistory = migrate_MsgHistory_MsgHistory old.msgHistory
    }


migrate_Code_Model : Evergreen.V59.Code.Model -> Evergreen.V60.Code.Model
migrate_Code_Model old =
    { head = migrate_Code_Types_Head old.head
    , module_ = old.module_
    , saved = SeqDict.empty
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
    , histories = SeqDict.empty
    , shared = SeqDict.empty
    , confirmUndo = Nothing
    }


migrate_Main_PowerAction : Evergreen.V59.Main.PowerAction -> Evergreen.V60.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V59.Main.PowerOff ->
            Evergreen.V60.Main.PowerOff

        Evergreen.V59.Main.Restart ->
            Evergreen.V60.Main.Restart


migrate_MsgHistory_MsgHistory : Evergreen.V59.MsgHistory.MsgHistory -> Evergreen.V60.MsgHistory.MsgHistory
migrate_MsgHistory_MsgHistory old =
    Evergreen.V60.MsgHistory.empty


migrate_PictureZoom_Model : Evergreen.V59.PictureZoom.Model -> Evergreen.V60.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_Replay_Model : Evergreen.V59.Replay.Model -> Evergreen.V60.Replay.Model
migrate_Replay_Model old =
    { selected = old.selected
    , showRoutine = old.showRoutine
    , expanded = old.expanded
    , stepping = Nothing

    {- stepping is new in version 60 -}
    , places = List.map migrate_Replay_Types_Place old.places
    , openLines = old.openLines
    , wanted = ""

    {- wanted is new in version 60 -}
    , stepper = migrate_Replay_Stepper_Stepper old.stepper
    }


migrate_TypeCheck_TypeCheckCache : Evergreen.V59.TypeCheck.TypeCheckCache -> Evergreen.V60.TypeCheck.TypeCheckCache
migrate_TypeCheck_TypeCheckCache old =
    Evergreen.V60.TypeCheck.emptyCache


migrate_Ui_LazyCache : Evergreen.V59.Ui.LazyCache old_id -> Evergreen.V60.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V60.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V59.Ui.Model old_id -> Evergreen.V60.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState = migrate_Ui_UiState migrate_id old.uiState
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_UiId_App : Evergreen.V59.UiId.App -> Evergreen.V60.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V59.UiId.AboutApp ->
            Evergreen.V60.UiId.AboutApp

        Evergreen.V59.UiId.NewsApp ->
            Evergreen.V60.UiId.NewsApp

        Evergreen.V59.UiId.HackerNewsApp ->
            Evergreen.V60.UiId.HackerNewsApp

        Evergreen.V59.UiId.EmailApp ->
            Evergreen.V60.UiId.EmailApp

        Evergreen.V59.UiId.WebViewerApp ->
            Evergreen.V60.UiId.WebViewerApp

        Evergreen.V59.UiId.AsciiCollabApp ->
            Evergreen.V60.UiId.AsciiCollabApp

        Evergreen.V59.UiId.CalculatorApp ->
            Evergreen.V60.UiId.CalculatorApp

        Evergreen.V59.UiId.TicTacToeApp ->
            Evergreen.V60.UiId.TicTacToeApp

        Evergreen.V59.UiId.PaintApp ->
            Evergreen.V60.UiId.PaintApp

        Evergreen.V59.UiId.VectorEditorApp ->
            Evergreen.V60.UiId.VectorEditorApp

        Evergreen.V59.UiId.EditorApp ->
            Evergreen.V60.UiId.EditorApp

        Evergreen.V59.UiId.CodeApp ->
            Evergreen.V60.UiId.CodeApp

        Evergreen.V59.UiId.MediaViewerApp ->
            Evergreen.V60.UiId.MediaViewerApp

        Evergreen.V59.UiId.InstallApp ->
            Evergreen.V60.UiId.InstallApp

        Evergreen.V59.UiId.GitApp ->
            Evergreen.V60.UiId.GitApp

        Evergreen.V59.UiId.ModelViewerApp ->
            Evergreen.V60.UiId.ModelViewerApp

        Evergreen.V59.UiId.MidiViewerApp ->
            Evergreen.V60.UiId.MidiViewerApp

        Evergreen.V59.UiId.DebugApp ->
            Evergreen.V60.UiId.DebugApp

        Evergreen.V59.UiId.NetworkApp ->
            Evergreen.V60.UiId.NetworkApp

        Evergreen.V59.UiId.WeatherApp ->
            Evergreen.V60.UiId.WeatherApp

        Evergreen.V59.UiId.ChessApp ->
            Evergreen.V60.UiId.ChessApp

        Evergreen.V59.UiId.BlueskyApp ->
            Evergreen.V60.UiId.BlueskyApp

        Evergreen.V59.UiId.BlogsApp ->
            Evergreen.V60.UiId.BlogsApp

        Evergreen.V59.UiId.RedditApp ->
            Evergreen.V60.UiId.RedditApp

        Evergreen.V59.UiId.GameBoyApp ->
            Evergreen.V60.UiId.GameBoyApp

        Evergreen.V59.UiId.WorldMapApp ->
            Evergreen.V60.UiId.WorldMapApp

        Evergreen.V59.UiId.WikipediaApp ->
            Evergreen.V60.UiId.WikipediaApp

        Evergreen.V59.UiId.MusicApp ->
            Evergreen.V60.UiId.MusicApp

        Evergreen.V59.UiId.SpreadsheetApp ->
            Evergreen.V60.UiId.SpreadsheetApp

        Evergreen.V59.UiId.SyncthingApp ->
            Evergreen.V60.UiId.SyncthingApp

        Evergreen.V59.UiId.AtChatApp ->
            Evergreen.V60.UiId.AtChatApp

        Evergreen.V59.UiId.ReplayApp ->
            Evergreen.V60.UiId.ReplayApp


migrate_UiId_UiId : Evergreen.V59.UiId.UiId -> Evergreen.V60.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V59.UiId.DebugInfo w3_x0 ->
            Evergreen.V60.UiId.DebugInfo w3_x0

        Evergreen.V59.UiId.Editor w3_x0 ->
            Evergreen.V60.UiId.Editor w3_x0

        Evergreen.V59.UiId.Weather w3_x0 ->
            Evergreen.V60.UiId.Weather w3_x0

        Evergreen.V59.UiId.PowerOffButton ->
            Evergreen.V60.UiId.PowerOffButton

        Evergreen.V59.UiId.RestartButton ->
            Evergreen.V60.UiId.RestartButton

        Evergreen.V59.UiId.ConfirmPowerButton ->
            Evergreen.V60.UiId.ConfirmPowerButton

        Evergreen.V59.UiId.CancelPowerButton ->
            Evergreen.V60.UiId.CancelPowerButton

        Evergreen.V59.UiId.RetryJobButton w3_x0 ->
            Evergreen.V60.UiId.RetryJobButton w3_x0

        Evergreen.V59.UiId.StopJobButton w3_x0 ->
            Evergreen.V60.UiId.StopJobButton w3_x0

        Evergreen.V59.UiId.NotificationButton w3_x0 ->
            Evergreen.V60.UiId.NotificationButton w3_x0

        Evergreen.V59.UiId.BrightnessDownButton ->
            Evergreen.V60.UiId.BrightnessDownButton

        Evergreen.V59.UiId.BrightnessUpButton ->
            Evergreen.V60.UiId.BrightnessUpButton

        Evergreen.V59.UiId.VolumeDownButton ->
            Evergreen.V60.UiId.VolumeDownButton

        Evergreen.V59.UiId.VolumeUpButton ->
            Evergreen.V60.UiId.VolumeUpButton

        Evergreen.V59.UiId.MuteButton ->
            Evergreen.V60.UiId.MuteButton

        Evergreen.V59.UiId.TestSoundButton ->
            Evergreen.V60.UiId.TestSoundButton

        Evergreen.V59.UiId.Network w3_x0 ->
            Evergreen.V60.UiId.Network w3_x0

        Evergreen.V59.UiId.Calculator w3_x0 ->
            Evergreen.V60.UiId.Calculator w3_x0

        Evergreen.V59.UiId.TicTacToe w3_x0 ->
            Evergreen.V60.UiId.TicTacToe w3_x0

        Evergreen.V59.UiId.Paint w3_x0 ->
            Evergreen.V60.UiId.Paint (migrate_Paint_Types_UiId w3_x0)

        Evergreen.V59.UiId.Code w3_x0 ->
            Evergreen.V60.UiId.Code (migrate_Code_Types_UiId w3_x0)

        Evergreen.V59.UiId.News w3_x0 ->
            Evergreen.V60.UiId.News w3_x0

        Evergreen.V59.UiId.HackerNews w3_x0 ->
            Evergreen.V60.UiId.HackerNews w3_x0

        Evergreen.V59.UiId.AsciiCollab w3_x0 ->
            Evergreen.V60.UiId.AsciiCollab w3_x0

        Evergreen.V59.UiId.Email w3_x0 ->
            Evergreen.V60.UiId.Email w3_x0

        Evergreen.V59.UiId.WebViewer w3_x0 ->
            Evergreen.V60.UiId.WebViewer w3_x0

        Evergreen.V59.UiId.MediaViewer w3_x0 ->
            Evergreen.V60.UiId.MediaViewer w3_x0

        Evergreen.V59.UiId.Install w3_x0 ->
            Evergreen.V60.UiId.Install w3_x0

        Evergreen.V59.UiId.Git w3_x0 ->
            Evergreen.V60.UiId.Git w3_x0

        Evergreen.V59.UiId.ModelViewer w3_x0 ->
            Evergreen.V60.UiId.ModelViewer w3_x0

        Evergreen.V59.UiId.MidiViewer w3_x0 ->
            Evergreen.V60.UiId.MidiViewer w3_x0

        Evergreen.V59.UiId.VectorEditor w3_x0 ->
            Evergreen.V60.UiId.VectorEditor (migrate_VectorEditor_Types_UiId w3_x0)

        Evergreen.V59.UiId.Chess w3_x0 ->
            Evergreen.V60.UiId.Chess w3_x0

        Evergreen.V59.UiId.Bluesky w3_x0 ->
            Evergreen.V60.UiId.Bluesky w3_x0

        Evergreen.V59.UiId.Blogs w3_x0 ->
            Evergreen.V60.UiId.Blogs w3_x0

        Evergreen.V59.UiId.Reddit w3_x0 ->
            Evergreen.V60.UiId.Reddit w3_x0

        Evergreen.V59.UiId.GameBoy w3_x0 ->
            Evergreen.V60.UiId.GameBoy w3_x0

        Evergreen.V59.UiId.WorldMap w3_x0 ->
            Evergreen.V60.UiId.WorldMap w3_x0

        Evergreen.V59.UiId.Wikipedia w3_x0 ->
            Evergreen.V60.UiId.Wikipedia w3_x0

        Evergreen.V59.UiId.Music w3_x0 ->
            Evergreen.V60.UiId.Music w3_x0

        Evergreen.V59.UiId.Spreadsheet w3_x0 ->
            Evergreen.V60.UiId.Spreadsheet w3_x0

        Evergreen.V59.UiId.Syncthing w3_x0 ->
            Evergreen.V60.UiId.Syncthing w3_x0

        Evergreen.V59.UiId.AtChat w3_x0 ->
            Evergreen.V60.UiId.AtChat w3_x0

        Evergreen.V59.UiId.Replay w3_x0 ->
            Evergreen.V60.UiId.Replay (migrate_Replay_Types_UiId w3_x0)

        Evergreen.V59.UiId.SaveablePicture w3_x0 ->
            Evergreen.V60.UiId.SaveablePicture w3_x0

        Evergreen.V59.UiId.SavePictureButton w3_x0 ->
            Evergreen.V60.UiId.SavePictureButton w3_x0

        Evergreen.V59.UiId.PictureZoomOverlay ->
            Evergreen.V60.UiId.PictureZoomOverlay

        Evergreen.V59.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V60.UiId.UiSourceMapLine w3_x0

        Evergreen.V59.UiId.Lazy w3_x0 ->
            Evergreen.V60.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V59.UiId.AppListOverlay ->
            Evergreen.V60.UiId.AppListOverlay

        Evergreen.V59.UiId.AppListStart w3_x0 ->
            Evergreen.V60.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V59.UiId.AppListText ->
            Evergreen.V60.UiId.AppListText


migrate_Workers_Job : Evergreen.V59.Workers.Job -> Evergreen.V60.Workers.Job
migrate_Workers_Job old =
    case old of
        Evergreen.V59.Workers.SelfTest w3_x0 ->
            Evergreen.V60.Workers.SelfTest w3_x0

        Evergreen.V59.Workers.TypeCheck w3_x0 ->
            Evergreen.V60.Workers.TypeCheck (migrate_TypeCheck_Run_Job w3_x0)

        Evergreen.V59.Workers.TypeCheckRules w3_x0 ->
            Evergreen.V60.Workers.TypeCheckRules (migrate_TypeCheck_Run_RulesJob w3_x0)

        Evergreen.V59.Workers.DecodePicture w3_x0 w3_x1 ->
            Evergreen.V60.Workers.DecodePicture w3_x0 w3_x1

        Evergreen.V59.Workers.StudyPicture w3_x0 ->
            Evergreen.V60.Workers.StudyPicture w3_x0

        Evergreen.V59.Workers.UnlockPicture w3_x0 w3_x1 w3_x2 ->
            Evergreen.V60.Workers.UnlockPicture w3_x0 w3_x1 w3_x2

        Evergreen.V59.Workers.WorkOutChessMove w3_x0 ->
            Evergreen.V60.Workers.WorkOutChessMove w3_x0


migrate_Code_Types_Actions : Evergreen.V59.Code.Types.Actions -> Evergreen.V60.Code.Types.Actions
migrate_Code_Types_Actions old =
    { module_ = old.module_
    , declaration = old.declaration
    , unannotated = old.unannotated
    , step = migrate_Code_Types_ActionsStep old.step
    }


migrate_Code_Types_BuildStatus : Evergreen.V59.Code.Types.BuildStatus -> Evergreen.V60.Code.Types.BuildStatus
migrate_Code_Types_BuildStatus old =
    case old of
        Evergreen.V59.Code.Types.BuildRunning w3_x0 ->
            Evergreen.V60.Code.Types.BuildRunning w3_x0

        Evergreen.V59.Code.Types.BuildFailed w3_x0 w3_x1 ->
            Evergreen.V60.Code.Types.BuildFailed w3_x0 w3_x1

        Evergreen.V59.Code.Types.Built w3_x0 ->
            Evergreen.V60.Code.Types.Built w3_x0


migrate_Code_Types_Git : Evergreen.V59.Code.Types.Git -> Evergreen.V60.Code.Types.Git
migrate_Code_Types_Git old =
    { status = migrate_Code_Types_GitStatus old.status
    , requests = old.requests
    }


migrate_Code_Types_Head : Evergreen.V59.Code.Types.Head -> Evergreen.V60.Code.Types.Head
migrate_Code_Types_Head old =
    { commit = old.commit
    , branch = old.branch
    , files = SeqDict.empty
    }


migrate_Code_Types_Place : Evergreen.V59.Code.Types.Place -> Evergreen.V60.Code.Types.Place
migrate_Code_Types_Place old =
    { module_ = old.module_
    , position = old.position
    , line = old.line
    }


migrate_Code_Types_Stash : Evergreen.V59.Code.Types.Stash -> Evergreen.V60.Code.Types.Stash
migrate_Code_Types_Stash old =
    { id = old.id
    , commit = old.commit
    , branch = old.branch
    , saved = SeqDict.empty
    , removed = old.removed
    , base = SeqDict.empty
    , baseKnown = old.baseKnown
    , reason = old.reason
    }


migrate_Code_Types_UsageList : Evergreen.V59.Code.Types.UsageList -> Evergreen.V60.Code.Types.UsageList
migrate_Code_Types_UsageList old =
    { module_ = old.module_
    , name = old.name
    , found = old.found
    }


migrate_PictureZoom_Zoom : Evergreen.V59.PictureZoom.Zoom -> Evergreen.V60.PictureZoom.Zoom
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


migrate_Replay_Stepper_Stepper : Evergreen.V59.Replay.Stepper.Stepper -> Evergreen.V60.Replay.Stepper.Stepper
migrate_Replay_Stepper_Stepper old =
    Evergreen.V60.Replay.Stepper.empty


migrate_Replay_Types_Place : Evergreen.V59.Replay.Types.Place -> Evergreen.V60.Replay.Types.Place
migrate_Replay_Types_Place old =
    case old of
        Evergreen.V59.Replay.Types.CallAt w3_x0 ->
            Evergreen.V60.Replay.Types.CallAt (migrate_Replay_Types_Key w3_x0)

        Evergreen.V59.Replay.Types.InnerCall w3_x0 w3_x1 ->
            Evergreen.V60.Replay.Types.InnerCall (migrate_Replay_Types_Key w3_x0) w3_x1


migrate_Ui_UiState : (old_id -> new_id) -> Evergreen.V59.Ui.UiState old_id -> Evergreen.V60.Ui.UiState new_id
migrate_Ui_UiState migrate_id old =
    case old of
        Evergreen.V59.Ui.UiState w3_x0 ->
            Evergreen.V60.Ui.UiState
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, migrate_Ui_ElementState w3_p1_v ))
                        (SeqDict.toList w3_x0)
                    )
                )


migrate_Code_Types_UiId : Evergreen.V59.Code.Types.UiId -> Evergreen.V60.Code.Types.UiId
migrate_Code_Types_UiId old =
    case old of
        Evergreen.V59.Code.Types.Window ->
            Evergreen.V60.Code.Types.Window

        Evergreen.V59.Code.Types.Input ->
            Evergreen.V60.Code.Types.Input

        Evergreen.V59.Code.Types.ModulesViewport ->
            Evergreen.V60.Code.Types.ModulesViewport

        Evergreen.V59.Code.Types.ModulesButton ->
            Evergreen.V60.Code.Types.ModulesButton

        Evergreen.V59.Code.Types.ModulesPanel ->
            Evergreen.V60.Code.Types.ModulesPanel

        Evergreen.V59.Code.Types.ModuleSearchInput ->
            Evergreen.V60.Code.Types.ModuleSearchInput

        Evergreen.V59.Code.Types.ModuleButton w3_x0 ->
            Evergreen.V60.Code.Types.ModuleButton w3_x0

        Evergreen.V59.Code.Types.SaveButton ->
            Evergreen.V60.Code.Types.SaveButton

        Evergreen.V59.Code.Types.RevertButton ->
            Evergreen.V60.Code.Types.RevertButton

        Evergreen.V59.Code.Types.BuildButton ->
            Evergreen.V60.Code.Types.BuildButton

        Evergreen.V59.Code.Types.DeployedButton ->
            Evergreen.V60.Code.Types.DeployedButton

        Evergreen.V59.Code.Types.ErrorsCloseButton ->
            Evergreen.V60.Code.Types.ErrorsCloseButton

        Evergreen.V59.Code.Types.ErrorsViewport ->
            Evergreen.V60.Code.Types.ErrorsViewport

        Evergreen.V59.Code.Types.CommitButton ->
            Evergreen.V60.Code.Types.CommitButton

        Evergreen.V59.Code.Types.CommitCloseButton ->
            Evergreen.V60.Code.Types.CommitCloseButton

        Evergreen.V59.Code.Types.CommitViewport ->
            Evergreen.V60.Code.Types.CommitViewport

        Evergreen.V59.Code.Types.TokenInput ->
            Evergreen.V60.Code.Types.TokenInput

        Evergreen.V59.Code.Types.MessageInput ->
            Evergreen.V60.Code.Types.MessageInput

        Evergreen.V59.Code.Types.PushButton ->
            Evergreen.V60.Code.Types.PushButton

        Evergreen.V59.Code.Types.FindInput ->
            Evergreen.V60.Code.Types.FindInput

        Evergreen.V59.Code.Types.MatchCaseCheckbox ->
            Evergreen.V60.Code.Types.MatchCaseCheckbox

        Evergreen.V59.Code.Types.WholeWordCheckbox ->
            Evergreen.V60.Code.Types.WholeWordCheckbox

        Evergreen.V59.Code.Types.ReplaceInput ->
            Evergreen.V60.Code.Types.ReplaceInput

        Evergreen.V59.Code.Types.FindPreviousButton ->
            Evergreen.V60.Code.Types.FindPreviousButton

        Evergreen.V59.Code.Types.FindNextButton ->
            Evergreen.V60.Code.Types.FindNextButton

        Evergreen.V59.Code.Types.ReplaceButton ->
            Evergreen.V60.Code.Types.ReplaceButton

        Evergreen.V59.Code.Types.ReplaceAllButton ->
            Evergreen.V60.Code.Types.ReplaceAllButton

        Evergreen.V59.Code.Types.FindCloseButton ->
            Evergreen.V60.Code.Types.FindCloseButton

        Evergreen.V59.Code.Types.UsagesViewport ->
            Evergreen.V60.Code.Types.UsagesViewport

        Evergreen.V59.Code.Types.UsageButton w3_x0 ->
            Evergreen.V60.Code.Types.UsageButton w3_x0

        Evergreen.V59.Code.Types.UsagesCloseButton ->
            Evergreen.V60.Code.Types.UsagesCloseButton

        Evergreen.V59.Code.Types.ProblemsViewport ->
            Evergreen.V60.Code.Types.ProblemsViewport

        Evergreen.V59.Code.Types.NextProblem ->
            Evergreen.V60.Code.Types.NextProblem

        Evergreen.V59.Code.Types.FixButton ->
            Evergreen.V60.Code.Types.FixButton

        Evergreen.V59.Code.Types.ActionButton w3_x0 ->
            Evergreen.V60.Code.Types.ActionButton w3_x0

        Evergreen.V59.Code.Types.MoveTargetInput ->
            Evergreen.V60.Code.Types.MoveTargetInput

        Evergreen.V59.Code.Types.MoveTargetButton w3_x0 ->
            Evergreen.V60.Code.Types.MoveTargetButton w3_x0

        Evergreen.V59.Code.Types.RenameInput ->
            Evergreen.V60.Code.Types.RenameInput

        Evergreen.V59.Code.Types.NewAppButton ->
            Evergreen.V60.Code.Types.NewAppButton

        Evergreen.V59.Code.Types.NewAppViewport ->
            Evergreen.V60.Code.Types.NewAppViewport

        Evergreen.V59.Code.Types.NewAppInput ->
            Evergreen.V60.Code.Types.NewAppInput

        Evergreen.V59.Code.Types.NewAppCreateButton ->
            Evergreen.V60.Code.Types.NewAppCreateButton

        Evergreen.V59.Code.Types.NewAppCloseButton ->
            Evergreen.V60.Code.Types.NewAppCloseButton


migrate_Replay_Types_UiId : Evergreen.V59.Replay.Types.UiId -> Evergreen.V60.Replay.Types.UiId
migrate_Replay_Types_UiId old =
    case old of
        Evergreen.V59.Replay.Types.MsgsViewport ->
            Evergreen.V60.Replay.Types.MsgsViewport

        Evergreen.V59.Replay.Types.MsgButton w3_x0 ->
            Evergreen.V60.Replay.Types.MsgButton w3_x0

        Evergreen.V59.Replay.Types.ShowRoutineCheckbox ->
            Evergreen.V60.Replay.Types.ShowRoutineCheckbox

        Evergreen.V59.Replay.Types.RecordButton ->
            Evergreen.V60.Replay.Types.RecordButton

        Evergreen.V59.Replay.Types.DetailsViewport ->
            Evergreen.V60.Replay.Types.DetailsViewport

        Evergreen.V59.Replay.Types.ValueButton w3_x0 ->
            Evergreen.V60.Replay.Types.ValueButton w3_x0

        Evergreen.V59.Replay.Types.StepButton ->
            Evergreen.V60.Replay.Types.StopSteppingButton

        {- StepButton's arguments changed in version 60 -}
        Evergreen.V59.Replay.Types.StopSteppingButton ->
            Evergreen.V60.Replay.Types.StopSteppingButton

        Evergreen.V59.Replay.Types.LevelButton w3_x0 ->
            Evergreen.V60.Replay.Types.LevelButton w3_x0

        Evergreen.V59.Replay.Types.PlaceButton w3_x0 ->
            Evergreen.V60.Replay.Types.PlaceButton (migrate_Replay_Types_Place w3_x0)

        Evergreen.V59.Replay.Types.LineButton w3_x0 ->
            Evergreen.V60.Replay.Types.LineButton w3_x0


migrate_UiId_LazyKey : Evergreen.V59.UiId.LazyKey -> Evergreen.V60.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V59.UiId.Restored ->
            Evergreen.V60.UiId.Restored


migrate_TypeCheck_Run_Job : Evergreen.V59.TypeCheck.Run.Job -> Evergreen.V60.TypeCheck.Run.Job
migrate_TypeCheck_Run_Job old =
    { text = old.text
    , imports = old.imports
    , fields = old.fields
    }


migrate_TypeCheck_Run_RulesJob : Evergreen.V59.TypeCheck.Run.RulesJob -> Evergreen.V60.TypeCheck.Run.RulesJob
migrate_TypeCheck_Run_RulesJob old =
    { collected = []
    , shown = Nothing
    }


migrate_Code_Types_ActionsStep : Evergreen.V59.Code.Types.ActionsStep -> Evergreen.V60.Code.Types.ActionsStep
migrate_Code_Types_ActionsStep old =
    case old of
        Evergreen.V59.Code.Types.ChoosingAction w3_x0 ->
            Evergreen.V60.Code.Types.ChoosingAction w3_x0

        Evergreen.V59.Code.Types.ChoosingModule w3_x0 w3_x1 ->
            Evergreen.V60.Code.Types.ChoosingModule w3_x0 w3_x1

        Evergreen.V59.Code.Types.Renaming ->
            Evergreen.V60.Code.Types.Renaming

        Evergreen.V59.Code.Types.ActionMessage w3_x0 w3_x1 ->
            Evergreen.V60.Code.Types.ActionMessage w3_x0 w3_x1


migrate_Code_Types_GitStatus : Evergreen.V59.Code.Types.GitStatus -> Evergreen.V60.Code.Types.GitStatus
migrate_Code_Types_GitStatus old =
    case old of
        Evergreen.V59.Code.Types.GitIdle ->
            Evergreen.V60.Code.Types.GitIdle

        Evergreen.V59.Code.Types.GitWorking w3_x0 ->
            Evergreen.V60.Code.Types.GitWorking (migrate_Code_Types_GitWork w3_x0)

        Evergreen.V59.Code.Types.GitPushed w3_x0 w3_x1 ->
            Evergreen.V60.Code.Types.GitPushed w3_x0 w3_x1

        Evergreen.V59.Code.Types.GitFailed w3_x0 w3_x1 ->
            Evergreen.V60.Code.Types.GitFailed w3_x0 w3_x1


migrate_PictureZoom_Leaving : Evergreen.V59.PictureZoom.Leaving -> Evergreen.V60.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V59.PictureZoom.Placement -> Evergreen.V60.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V59.PictureZoom.State -> Evergreen.V60.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V59.PictureZoom.Fetching w3_x0 ->
            Evergreen.V60.PictureZoom.Fetching w3_x0

        Evergreen.V59.PictureZoom.Decoding w3_x0 ->
            Evergreen.V60.PictureZoom.Decoding w3_x0

        Evergreen.V59.PictureZoom.Shown w3_x0 ->
            Evergreen.V60.PictureZoom.Shown w3_x0

        Evergreen.V59.PictureZoom.Failed ->
            Evergreen.V60.PictureZoom.Failed


migrate_Replay_Types_Key : Evergreen.V59.Replay.Types.Key -> Evergreen.V60.Replay.Types.Key
migrate_Replay_Types_Key old =
    old


migrate_Code_Types_GitWork : Evergreen.V59.Code.Types.GitWork -> Evergreen.V60.Code.Types.GitWork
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


migrate_Code_Types_GitStep : Evergreen.V59.Code.Types.GitStep -> Evergreen.V60.Code.Types.GitStep
migrate_Code_Types_GitStep old =
    case old of
        Evergreen.V59.Code.Types.GettingBase ->
            Evergreen.V60.Code.Types.GettingBase

        Evergreen.V59.Code.Types.SendingFile w3_x0 ->
            Evergreen.V60.Code.Types.SendingFile w3_x0

        Evergreen.V59.Code.Types.MakingTree ->
            Evergreen.V60.Code.Types.MakingTree

        Evergreen.V59.Code.Types.MakingCommit ->
            Evergreen.V60.Code.Types.MakingCommit

        Evergreen.V59.Code.Types.Pushing w3_x0 ->
            Evergreen.V60.Code.Types.Pushing w3_x0

        Evergreen.V59.Code.Types.MakingBranch w3_x0 w3_x1 ->
            Evergreen.V60.Code.Types.MakingBranch w3_x0 w3_x1


migrate_VectorEditor_Types_UiId : Evergreen.V55.VectorEditor.Types.UiId -> Evergreen.V60.VectorEditor.Types.UiId
migrate_VectorEditor_Types_UiId old =
    case old of
        Evergreen.V55.VectorEditor.Types.Canvas ->
            Evergreen.V60.VectorEditor.Types.Canvas

        Evergreen.V55.VectorEditor.Types.UndoButton ->
            Evergreen.V60.VectorEditor.Types.UndoButton

        Evergreen.V55.VectorEditor.Types.RedoButton ->
            Evergreen.V60.VectorEditor.Types.RedoButton

        Evergreen.V55.VectorEditor.Types.AddLayerButton ->
            Evergreen.V60.VectorEditor.Types.AddLayerButton

        Evergreen.V55.VectorEditor.Types.DuplicateButton ->
            Evergreen.V60.VectorEditor.Types.DuplicateButton

        Evergreen.V55.VectorEditor.Types.MirrorButton ->
            Evergreen.V60.VectorEditor.Types.MirrorButton

        Evergreen.V55.VectorEditor.Types.LayersViewport ->
            Evergreen.V60.VectorEditor.Types.LayersViewport

        Evergreen.V55.VectorEditor.Types.IconSizeButton w3_x0 ->
            Evergreen.V60.VectorEditor.Types.IconSizeButton w3_x0

        Evergreen.V55.VectorEditor.Types.LayerButton w3_x0 ->
            Evergreen.V60.VectorEditor.Types.LayerButton w3_x0

        Evergreen.V55.VectorEditor.Types.MoveLayerUpButton w3_x0 ->
            Evergreen.V60.VectorEditor.Types.MoveLayerUpButton w3_x0

        Evergreen.V55.VectorEditor.Types.MoveLayerDownButton w3_x0 ->
            Evergreen.V60.VectorEditor.Types.MoveLayerDownButton w3_x0

        Evergreen.V55.VectorEditor.Types.RemoveLayerButton w3_x0 ->
            Evergreen.V60.VectorEditor.Types.RemoveLayerButton w3_x0

        Evergreen.V55.VectorEditor.Types.ColorButton w3_x0 ->
            Evergreen.V60.VectorEditor.Types.ColorButton w3_x0

        Evergreen.V55.VectorEditor.Types.SaveButton ->
            Evergreen.V60.VectorEditor.Types.SaveButton

        Evergreen.V55.VectorEditor.Types.NameInput ->
            Evergreen.V60.VectorEditor.Types.NameInput

        Evergreen.V55.VectorEditor.Types.SavedViewport ->
            Evergreen.V60.VectorEditor.Types.SavedViewport

        Evergreen.V55.VectorEditor.Types.SavedButton w3_x0 ->
            Evergreen.V60.VectorEditor.Types.SavedButton w3_x0

        Evergreen.V55.VectorEditor.Types.DeleteSavedButton w3_x0 ->
            Evergreen.V60.VectorEditor.Types.DeleteSavedButton w3_x0

        Evergreen.V55.VectorEditor.Types.UsagesViewport ->
            Evergreen.V60.VectorEditor.Types.UsagesViewport

        Evergreen.V55.VectorEditor.Types.UsageButton w3_x0 ->
            Evergreen.V60.VectorEditor.Types.UsageButton w3_x0


migrate_Paint_Types_UiId : Evergreen.V58.Paint.Types.UiId -> Evergreen.V60.Paint.Types.UiId
migrate_Paint_Types_UiId old =
    case old of
        Evergreen.V58.Paint.Types.ClearButton ->
            Evergreen.V60.Paint.Types.ClearButton

        Evergreen.V58.Paint.Types.UndoButton ->
            Evergreen.V60.Paint.Types.UndoButton

        Evergreen.V58.Paint.Types.RedoButton ->
            Evergreen.V60.Paint.Types.RedoButton

        Evergreen.V58.Paint.Types.Canvas ->
            Evergreen.V60.Paint.Types.Canvas

        Evergreen.V58.Paint.Types.ColorButton w3_x0 ->
            Evergreen.V60.Paint.Types.ColorButton w3_x0

        Evergreen.V58.Paint.Types.TransparentButton ->
            Evergreen.V60.Paint.Types.TransparentButton

        Evergreen.V58.Paint.Types.BrushButton w3_x0 ->
            Evergreen.V60.Paint.Types.BrushButton w3_x0

        Evergreen.V58.Paint.Types.ToolButton w3_x0 ->
            Evergreen.V60.Paint.Types.ToolButton (migrate_Paint_Types_Tool w3_x0)

        Evergreen.V58.Paint.Types.SizeButton w3_x0 w3_x1 ->
            Evergreen.V60.Paint.Types.SizeButton w3_x0 w3_x1

        Evergreen.V58.Paint.Types.SaveButton ->
            Evergreen.V60.Paint.Types.SaveButton

        Evergreen.V58.Paint.Types.NameInput ->
            Evergreen.V60.Paint.Types.NameInput

        Evergreen.V58.Paint.Types.LoadButton ->
            Evergreen.V60.Paint.Types.LoadButton

        Evergreen.V58.Paint.Types.PicturesViewport ->
            Evergreen.V60.Paint.Types.PicturesViewport

        Evergreen.V58.Paint.Types.SavedButton w3_x0 ->
            Evergreen.V60.Paint.Types.SavedButton w3_x0

        Evergreen.V58.Paint.Types.DeleteButton w3_x0 ->
            Evergreen.V60.Paint.Types.DeleteButton w3_x0

        Evergreen.V58.Paint.Types.UsagesViewport ->
            Evergreen.V60.Paint.Types.UsagesViewport

        Evergreen.V58.Paint.Types.UsageButton w3_x0 ->
            Evergreen.V60.Paint.Types.UsageButton w3_x0

        Evergreen.V58.Paint.Types.SpriteButton w3_x0 w3_x1 ->
            Evergreen.V60.Paint.Types.SpriteButton w3_x0 w3_x1

        Evergreen.V58.Paint.Types.ColorSlider w3_x0 ->
            Evergreen.V60.Paint.Types.ColorSlider w3_x0

        Evergreen.V58.Paint.Types.SpaceButton w3_x0 ->
            Evergreen.V60.Paint.Types.SpaceButton (migrate_Paint_Types_Space w3_x0)

        Evergreen.V58.Paint.Types.PickButton ->
            Evergreen.V60.Paint.Types.PickButton

        Evergreen.V58.Paint.Types.ZoomOutButton ->
            Evergreen.V60.Paint.Types.ZoomOutButton

        Evergreen.V58.Paint.Types.ZoomInButton ->
            Evergreen.V60.Paint.Types.ZoomInButton

        Evergreen.V58.Paint.Types.ActualSizeButton ->
            Evergreen.V60.Paint.Types.ActualSizeButton

        Evergreen.V58.Paint.Types.FitButton ->
            Evergreen.V60.Paint.Types.FitButton


migrate_Paint_Types_Space : Evergreen.V58.Paint.Types.Space -> Evergreen.V60.Paint.Types.Space
migrate_Paint_Types_Space old =
    case old of
        Evergreen.V58.Paint.Types.Rgb ->
            Evergreen.V60.Paint.Types.Rgb

        Evergreen.V58.Paint.Types.Hsl ->
            Evergreen.V60.Paint.Types.Hsl

        Evergreen.V58.Paint.Types.Hsv ->
            Evergreen.V60.Paint.Types.Hsv

        Evergreen.V58.Paint.Types.Lab ->
            Evergreen.V60.Paint.Types.Lab


migrate_Paint_Types_Tool : Evergreen.V58.Paint.Types.Tool -> Evergreen.V60.Paint.Types.Tool
migrate_Paint_Types_Tool old =
    case old of
        Evergreen.V58.Paint.Types.Pen ->
            Evergreen.V60.Paint.Types.Pen

        Evergreen.V58.Paint.Types.Fill ->
            Evergreen.V60.Paint.Types.Fill


migrate_Paint_Model : Evergreen.V58.Paint.Model -> Evergreen.V60.Paint.Model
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
    , zoom = old.zoom
    , offset = old.offset
    , panning = old.panning
    }


migrate_Paint_Canvas : Evergreen.V58.Paint.Canvas -> Evergreen.V60.Paint.Canvas
migrate_Paint_Canvas old =
    { across = old.across
    , chunks = old.chunks
    }


migrate_Paint_Saved : Evergreen.V58.Paint.Saved -> Evergreen.V60.Paint.Saved
migrate_Paint_Saved old =
    old


migrate_Paint_Stroke : Evergreen.V58.Paint.Stroke -> Evergreen.V60.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }


migrate_MediaViewer_Item : Evergreen.V59.MediaViewer.Item -> Evergreen.V60.MediaViewer.Item
migrate_MediaViewer_Item old =
    case old of
        Evergreen.V59.MediaViewer.Recording w3_x0 ->
            Evergreen.V60.MediaViewer.Recording (LargeData.migrate w3_x0)

        Evergreen.V59.MediaViewer.SavedPicture w3_x0 ->
            Evergreen.V60.MediaViewer.SavedPicture w3_x0

        Evergreen.V59.MediaViewer.Video w3_x0 ->
            Evergreen.V60.MediaViewer.Video w3_x0


migrate_Ui_ScreenRecording : Evergreen.V59.Ui.ScreenRecording -> Evergreen.V60.Ui.ScreenRecording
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


migrate_NonemptyArray_NonemptyArray :
    (old_a -> new_a)
    -> Evergreen.V52.NonemptyArray.NonemptyArray old_a
    -> Evergreen.V52.NonemptyArray.NonemptyArray new_a
migrate_NonemptyArray_NonemptyArray migrate_a old =
    case old of
        Evergreen.V52.NonemptyArray.NonemptyArray w3_x0 w3_x1 ->
            Evergreen.V52.NonemptyArray.NonemptyArray (migrate_a w3_x0) (Array.map migrate_a w3_x1)


migrate_Ui_ElementCompact : Evergreen.V59.Ui.ElementCompact -> Evergreen.V60.Ui.ElementCompact
migrate_Ui_ElementCompact old =
    case old of
        Evergreen.V59.Ui.CompactTextInput w3_x0 ->
            Evergreen.V60.Ui.CompactTextInput w3_x0

        Evergreen.V59.Ui.CompactTextInputMultiline w3_x0 ->
            Evergreen.V60.Ui.CompactTextInputMultiline w3_x0

        Evergreen.V59.Ui.CompactCodeEditor w3_x0 ->
            Evergreen.V60.Ui.CompactCodeEditor
                ((\w3_r1 ->
                    { state = migrate_CodeEditor_Model w3_r1.state
                    , style = migrate_CodeEditor_Style w3_r1.style
                    , underlines = migrate_CodeEditor_Underlines w3_r1.underlines
                    }
                 )
                    w3_x0
                )

        Evergreen.V59.Ui.CompactText w3_x0 ->
            Evergreen.V60.Ui.CompactText
                ((\w3_r1 ->
                    { fontSize = w3_r1.fontSize
                    , segments = w3_r1.segments
                    , cachedSize = migrate_Coord_Coord w3_r1.cachedSize
                    }
                 )
                    w3_x0
                )

        Evergreen.V59.Ui.CompactButton w3_x0 w3_x1 ->
            Evergreen.V60.Ui.CompactButton
                ((\w3_r1 ->
                    { state = w3_r1.state
                    , pad = migrate_Ui_Padding w3_r1.pad
                    , style = migrate_Ui_Style w3_r1.style
                    , borderAndFillFocus = migrate_Ui_Style w3_r1.borderAndFillFocus
                    , borderAndFillHover = migrate_Ui_Style w3_r1.borderAndFillHover
                    , cachedSize = migrate_Coord_Coord w3_r1.cachedSize
                    , inFront = List.map migrate_Ui_NodeId w3_r1.inFront
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)

        Evergreen.V59.Ui.CompactRow w3_x0 w3_x1 ->
            Evergreen.V60.Ui.CompactRow (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V59.Ui.CompactColumn w3_x0 w3_x1 ->
            Evergreen.V60.Ui.CompactColumn (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V59.Ui.CompactSingle w3_x0 w3_x1 ->
            Evergreen.V60.Ui.CompactSingle
                ((\w3_r1 ->
                    { pad = migrate_Ui_Padding w3_r1.pad
                    , style = migrate_Ui_Style w3_r1.style
                    , cachedSize = migrate_Coord_Coord w3_r1.cachedSize
                    , hasId = w3_r1.hasId
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)

        Evergreen.V59.Ui.CompactInFront w3_x0 w3_x1 ->
            Evergreen.V60.Ui.CompactInFront
                ((\w3_r1 -> { cachedSize = migrate_Coord_Coord w3_r1.cachedSize }) w3_x0)
                (List.map (\( w3_t2_0, w3_t2_1 ) -> ( migrate_Coord_Coord w3_t2_0, migrate_Ui_NodeId w3_t2_1 )) w3_x1)

        Evergreen.V59.Ui.CompactQuads w3_x0 ->
            Evergreen.V60.Ui.CompactQuads
                ((\w3_r1 ->
                    { size = migrate_Coord_Coord w3_r1.size
                    , triangles = List.map migrate_Sprite_Triangle w3_r1.triangles
                    }
                 )
                    w3_x0
                )

        Evergreen.V59.Ui.CompactPicture w3_x0 ->
            Evergreen.V60.Ui.CompactPicture
                ((\w3_r1 ->
                    { size = migrate_Coord_Coord w3_r1.size
                    , scale = w3_r1.scale
                    , image = w3_r1.image
                    , sampling = w3_r1.sampling
                    }
                 )
                    w3_x0
                )

        Evergreen.V59.Ui.CompactEmpty ->
            Evergreen.V60.Ui.CompactEmpty

        Evergreen.V59.Ui.CompactViewport w3_x0 w3_x1 ->
            Evergreen.V60.Ui.CompactViewport
                ((\w3_r1 ->
                    { state = migrate_Ui_ViewportModel w3_r1.state
                    , viewportHeight = Quantity.unsafe (Quantity.unwrap w3_r1.viewportHeight)
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)


migrate_Ui_Frame : Evergreen.V59.Ui.Frame -> Evergreen.V60.Ui.Frame
migrate_Ui_Frame old =
    { time = old.time
    , uiScale = old.uiScale
    , root = migrate_Ui_NodeId old.root
    }


migrate_CodeEditor_Model : Evergreen.V59.CodeEditor.Model -> Evergreen.V60.CodeEditor.Model
migrate_CodeEditor_Model old =
    { document = migrate_CodeEditor_Document_Document old.document
    , cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    , undoHistory = List.map migrate_CodeEditor_Step old.undoHistory
    , redoHistory = List.map migrate_CodeEditor_Step old.redoHistory
    , lastClick = old.lastClick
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


migrate_CodeEditor_Style : Evergreen.V59.CodeEditor.Style -> Evergreen.V60.CodeEditor.Style
migrate_CodeEditor_Style old =
    { fontSize = old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_CodeEditor_Underlines : Evergreen.V59.CodeEditor.Underlines -> Evergreen.V60.CodeEditor.Underlines
migrate_CodeEditor_Underlines old =
    { revision = old.revision
    , regions = old.regions
    }


migrate_Coord_Coord : Evergreen.V59.Coord.Coord old_units -> Evergreen.V59.Coord.Coord new_units
migrate_Coord_Coord old =
    (\( w3_t1_0, w3_t1_1 ) -> ( Quantity.unsafe (Quantity.unwrap w3_t1_0), Quantity.unsafe (Quantity.unwrap w3_t1_1) ))
        old


migrate_Sprite_Triangle : Evergreen.V59.Sprite.Triangle old_units -> Evergreen.V59.Sprite.Triangle new_units
migrate_Sprite_Triangle old =
    case old of
        Evergreen.V59.Sprite.Triangle w3_x0 ->
            Evergreen.V59.Sprite.Triangle w3_x0


migrate_Ui_NodeId : Evergreen.V59.Ui.NodeId -> Evergreen.V60.Ui.NodeId
migrate_Ui_NodeId old =
    old


migrate_Ui_Padding : Evergreen.V59.Ui.Padding -> Evergreen.V60.Ui.Padding
migrate_Ui_Padding old =
    { top = old.top
    , bottom = old.bottom
    , left = old.left
    , right = old.right
    }


migrate_Ui_RowColumn : Evergreen.V59.Ui.RowColumn -> Evergreen.V60.Ui.RowColumn
migrate_Ui_RowColumn old =
    { gap = old.gap
    , cachedSize = migrate_Coord_Coord old.cachedSize
    }


migrate_Ui_Style : Evergreen.V59.Ui.Style -> Evergreen.V60.Ui.Style
migrate_Ui_Style old =
    case old of
        Evergreen.V59.Ui.NoBorderOrFill ->
            Evergreen.V60.Ui.NoBorderOrFill

        Evergreen.V59.Ui.BorderOnly w3_x0 ->
            Evergreen.V60.Ui.BorderOnly w3_x0

        Evergreen.V59.Ui.FillOnly w3_x0 ->
            Evergreen.V60.Ui.FillOnly w3_x0

        Evergreen.V59.Ui.BorderAndFill w3_x0 ->
            Evergreen.V60.Ui.BorderAndFill w3_x0

        Evergreen.V59.Ui.BorderFillAndDots w3_x0 ->
            Evergreen.V60.Ui.BorderFillAndDots w3_x0


migrate_Ui_ViewportModel : Evergreen.V59.Ui.ViewportModel -> Evergreen.V60.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_CodeEditor_Changes : Evergreen.V59.CodeEditor.Changes -> Evergreen.V60.CodeEditor.Changes
migrate_CodeEditor_Changes old =
    { revision = old.revision
    , key = old.key
    , ranges = old.ranges
    }


migrate_CodeEditor_Step : Evergreen.V59.CodeEditor.Step -> Evergreen.V60.CodeEditor.Step
migrate_CodeEditor_Step old =
    { changes = List.map migrate_CodeEditor_Change old.changes
    , before = migrate_CodeEditor_Selection old.before
    , after = migrate_CodeEditor_Selection old.after
    , revisionBefore = old.revisionBefore
    , revisionAfter = old.revisionAfter
    , time = old.time
    , shared = Nothing

    {- shared is new in version 60 -}
    }


migrate_CodeEditor_Document_Document :
    Evergreen.V59.CodeEditor.Document.Document
    -> Evergreen.V60.CodeEditor.Document.Document
migrate_CodeEditor_Document_Document old =
    { chunks = Array.map migrate_CodeEditor_Document_Chunk old.chunks
    , length = old.length
    , lineCount = old.lineCount
    , search = migrate_CodeEditor_Document_Search old.search
    , columns = old.columns
    , declarations = migrate_CodeEditor_Declarations_Declarations old.declarations
    }


migrate_CodeEditor_Change : Evergreen.V59.CodeEditor.Change -> Evergreen.V60.CodeEditor.Change
migrate_CodeEditor_Change old =
    { at = old.at
    , removed = old.removed
    , inserted = old.inserted
    }


migrate_CodeEditor_Selection : Evergreen.V59.CodeEditor.Selection -> Evergreen.V60.CodeEditor.Selection
migrate_CodeEditor_Selection old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    }


migrate_CodeEditor_Declarations_Declarations :
    Evergreen.V56.CodeEditor.Declarations.Declarations
    -> Evergreen.V60.CodeEditor.Declarations.Declarations
migrate_CodeEditor_Declarations_Declarations old =
    Evergreen.V60.CodeEditor.Declarations.empty


migrate_CodeEditor_Document_Chunk : Evergreen.V59.CodeEditor.Document.Chunk -> Evergreen.V60.CodeEditor.Document.Chunk
migrate_CodeEditor_Document_Chunk old =
    { lines = Array.map migrate_CodeEditor_Document_Line old.lines
    , chars = old.chars
    , rows = old.rows
    , rowsColumns = old.rowsColumns
    , matches = old.matches
    }


migrate_CodeEditor_Document_Search :
    Evergreen.V59.CodeEditor.Document.Search
    -> Evergreen.V60.CodeEditor.Document.Search
migrate_CodeEditor_Document_Search old =
    { needle = old.needle
    , options = migrate_CodeEditor_Document_SearchOptions old.options
    }


migrate_CodeEditor_Document_Line : Evergreen.V59.CodeEditor.Document.Line -> Evergreen.V60.CodeEditor.Document.Line
migrate_CodeEditor_Document_Line old =
    { text = old.text
    , length = old.length
    , start = old.start
    , matches = old.matches
    }


migrate_CodeEditor_Document_SearchOptions :
    Evergreen.V59.CodeEditor.Document.SearchOptions
    -> Evergreen.V60.CodeEditor.Document.SearchOptions
migrate_CodeEditor_Document_SearchOptions old =
    { matchCase = old.matchCase
    , wholeWord = old.wholeWord
    }


migrate_VectorEditor_Model : Evergreen.V57.VectorEditor.Model -> Evergreen.V60.VectorEditor.Model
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
    , deleting = Nothing

    {- deleting is new in version 60 -}
    }


migrate_VectorEditor_EditorState : Evergreen.V57.VectorEditor.EditorState -> Evergreen.V60.VectorEditor.EditorState
migrate_VectorEditor_EditorState old =
    { layers = List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_VectorEditor_Layer w3_t2_1 )) old.layers
    , currentLayer = old.currentLayer
    , selectedNodes = List.map migrate_VectorEditor_NodeId old.selectedNodes
    }


migrate_VectorEditor_NodeId : Evergreen.V57.VectorEditor.NodeId -> Evergreen.V60.VectorEditor.NodeId
migrate_VectorEditor_NodeId old =
    { pathIndex = old.pathIndex
    , nodeIndex = old.nodeIndex
    }


migrate_VectorEditor_Layer : Evergreen.V57.VectorEditor.Layer -> Evergreen.V60.VectorEditor.Layer
migrate_VectorEditor_Layer old =
    { paths = List.map (List.map migrate_VectorEditor_Node) old.paths
    , color = old.color
    }


migrate_VectorEditor_Node : Evergreen.V57.VectorEditor.Node -> Evergreen.V60.VectorEditor.Node
migrate_VectorEditor_Node old =
    { position = old.position
    , handlePrevious = old.handlePrevious
    , handleNext = old.handleNext
    }


migrate_Ui_ElementState : Evergreen.V59.Ui.ElementState -> Evergreen.V60.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V59.Ui.TextInputState w3_x0 ->
            Evergreen.V60.Ui.TextInputState w3_x0

        Evergreen.V59.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V60.Ui.TextInputMultilineState w3_x0

        Evergreen.V59.Ui.CodeEditorState w3_x0 ->
            Evergreen.V60.Ui.CodeEditorState (migrate_CodeEditor_Model w3_x0)

        Evergreen.V59.Ui.ViewportState w3_x0 ->
            Evergreen.V60.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V59.Ui.ButtonState w3_x0 ->
            Evergreen.V60.Ui.ButtonState w3_x0
