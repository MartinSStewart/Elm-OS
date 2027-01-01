module Evergreen.Migrate.V59 exposing (migrate_Ui_ScreenRecording, migrate_WebViewer_Picture, model)

{-| How a Model saved by version 58 becomes one of version 59 (changed: AudioFile.Format, Code.Model, Code.Types.UiId, CodeEditor.Document.Document, Main.Model, MediaViewer.Item, MediaViewer.Model, MediaViewer.Types.UiId, Sprite.UvSpace, Ui.Model, UiId.App, UiId.UiId, Workers.Job; new: Aac.Info, AtChat.BackendMsgLog.BackendMsgLog, AtChat.BackendMsgLog.BackendMsgLogData, AtChat.Call.CallId, AtChat.Call.ConnectionId, AtChat.Call.LocalChange, AtChat.Call.RecordingStatus, AtChat.Call.RemoteCallData, AtChat.Call.ServerChange, AtChat.ChannelDescription.ChannelDescription, AtChat.ChannelName.ChannelName, AtChat.Composing, AtChat.Connection, AtChat.Content, AtChat.CustomEmoji.CustomEmojiData, AtChat.CustomEmoji.CustomEmojiUrl, AtChat.CustomEmoji.EmojiName, AtChat.Discord.ErrorCode, AtChat.Discord.HttpError, AtChat.Discord.Id, AtChat.Discord.ImageHash, AtChat.Discord.OptionalData, AtChat.Discord.Overwrite, AtChat.Discord.PartialUser, AtChat.Discord.Permissions, AtChat.Discord.RateLimit, AtChat.Discord.Role, AtChat.Discord.RoleColors, AtChat.Discord.RoleOrUserId, AtChat.Discord.RoleTags, AtChat.Discord.StickerFormatType, AtChat.Discord.User, AtChat.Discord.UserDiscriminator, AtChat.DiscordUserData.DiscordUserLoadingData, AtChat.DmChannel.DiscordFrontendDmChannel, AtChat.DmChannel.E2eeEnabledData, AtChat.DmChannel.E2eeStatus, AtChat.DmChannel.FrontendDmChannel, AtChat.DmChannel.LoadedMessages, AtChat.DmChannelId.DmChannelId, AtChat.Drawing.AnchorType, AtChat.Drawing.Drawing, AtChat.Drawing.LocalChange, AtChat.Drawing.MessageAnchor, AtChat.Drawing.Stroke, AtChat.Effect.Http.Error, AtChat.Effect.Lamdera.ClientId, AtChat.Effect.Time.Era, AtChat.Effect.Time.Posix, AtChat.Effect.Time.Zone, AtChat.Effect.Websocket.CloseEventCode, AtChat.EmailAddress.EmailAddress, AtChat.Embed.Embed, AtChat.Embed.EmbedData, AtChat.Embed.EmbedImageData, AtChat.Embed.EmbedImageFormat, AtChat.Emoji.EmojiConfig, AtChat.Emoji.EmojiOrCustomEmoji, AtChat.Emoji.SkinTone, AtChat.Emoji.UnicodeEmoji, AtChat.Encryption.EncryptedData, AtChat.FileName.FileName, AtChat.FileStatus.AesPrivateKey, AtChat.FileStatus.Attachment, AtChat.FileStatus.BackendFileData, AtChat.FileStatus.ContentType, AtChat.FileStatus.EncryptedThumbnail, AtChat.FileStatus.ExposureTime, AtChat.FileStatus.FileData, AtChat.FileStatus.FileHash, AtChat.FileStatus.FileMetadata, AtChat.FileStatus.FileStatus, AtChat.FileStatus.ImageMetadata, AtChat.FileStatus.IsEncrypted, AtChat.FileStatus.Location, AtChat.FileStatus.Orientation, AtChat.FileStatus.PeerToPeerFile, AtChat.FileStatus.PeerToPeerId, AtChat.FileStatus.VideoMetadata, AtChat.Game.BackendGameData, AtChat.Game.FrontendGameData, AtChat.Game.LoadedMatch, AtChat.Game.LocalChange, AtChat.Game.MatchData, AtChat.Go.Action, AtChat.Go.ActionWithTime, AtChat.Go.BoardSize, AtChat.Go.KomiHalfPoints, AtChat.Go.LocalChange, AtChat.Go.Phase, AtChat.Go.Shared, AtChat.Go.Snapshot, AtChat.Go.Stone, AtChat.Go.TimeControl, AtChat.Go.ValidatedSetup, AtChat.GuildName.GuildName, AtChat.Id.AnyGuildId, AtChat.Id.AnyGuildOrDmId, AtChat.Id.DiscordGuildOrDmId, AtChat.Id.GuildOrDmId, AtChat.Id.Id, AtChat.Id.SlackGuildOrDmId, AtChat.Id.ThreadRoute, AtChat.Id.ThreadRouteWithMaybeMessage, AtChat.Id.ThreadRouteWithMessage, AtChat.Id.Viewing\_ChannelId, AtChat.Id.Viewing\_ChannelThreadId, AtChat.Id.Viewing\_DiscordChannelId, AtChat.Id.Viewing\_DiscordChannelThreadId, AtChat.Id.Viewing\_DiscordDmId, AtChat.Id.Viewing\_DmId, AtChat.Id.Viewing\_DmThreadId, AtChat.Id.Viewing\_SlackChannelId, AtChat.Id.Viewing\_SlackDmId, AtChat.IdArray.IdArray, AtChat.LinkedAndOtherDiscordUsers.DiscordFrontendCurrentUser, AtChat.LinkedAndOtherDiscordUsers.LinkedAndOtherDiscordUsers, AtChat.Local.ChangeId, AtChat.Local.Local, AtChat.LocalState.AdminData, AtChat.LocalState.AdminDataStatus, AtChat.LocalState.AdminData\_DeletedGuild, AtChat.LocalState.AdminData\_DiscordChannel, AtChat.LocalState.AdminData\_DiscordDmChannel, AtChat.LocalState.AdminData\_DiscordGuild, AtChat.LocalState.AdminData\_DmChannel, AtChat.LocalState.AdminData\_Guild, AtChat.LocalState.AdminData\_GuildChannel, AtChat.LocalState.AdminData\_SlackDmChannel, AtChat.LocalState.AdminData\_SlackWorkspace, AtChat.LocalState.AdminStatus, AtChat.LocalState.Archived, AtChat.LocalState.BackupContents, AtChat.LocalState.CallStatus, AtChat.LocalState.ConnectionData, AtChat.LocalState.DeleteOrphanedFilesStatus, AtChat.LocalState.DiscordCategory, AtChat.LocalState.DiscordFrontendChannel, AtChat.LocalState.DiscordFrontendGuild, AtChat.LocalState.DiscordGatewayStatus, AtChat.LocalState.DiscordRole, AtChat.LocalState.DiscordUserData\_ForAdmin, AtChat.LocalState.FrontendChannel, AtChat.LocalState.FrontendGuild, AtChat.LocalState.GuildMember, AtChat.LocalState.JoinGuildError, AtChat.LocalState.LastBackup, AtChat.LocalState.LastRequest, AtChat.LocalState.LoadingDiscordChannel, AtChat.LocalState.LoadingDiscordChannelStep, AtChat.LocalState.LocalState, AtChat.LocalState.LogWithTime, AtChat.LocalState.PrivateVapidKey, AtChat.LocalState.ServerSecretStatus, AtChat.LocalState.SlackFrontendChannel, AtChat.LocalState.SlackFrontendDmChannel, AtChat.LocalState.SlackFrontendWorkspace, AtChat.LocalState.WebsocketClosedEvent, AtChat.LocalState.WordSpellingGameStatus, AtChat.Log.Log, AtChat.LoggedInData, AtChat.LoginStep, AtChat.MembersAndOwner.MembersAndOwner, AtChat.Message.CallRecording, AtChat.Message.CallRecordingFile, AtChat.Message.CallRecordingZip, AtChat.Message.CallStartedData, AtChat.Message.ChangeAttachments, AtChat.Message.EncryptedUserTextMessageData, AtChat.Message.GameStartedData, AtChat.Message.GameType, AtChat.Message.Message, AtChat.Message.MessageContent, AtChat.Message.RepliedTo, AtChat.Message.RepliedToGame, AtChat.Message.ThreadRouteWithRepliedTo, AtChat.Message.UserTextMessageData, AtChat.Message.UserTextMessageDrawings, AtChat.MessageArray.MessageArray, AtChat.MessageArray.Run, AtChat.Model, AtChat.MuteSettings.IsMuted, AtChat.MuteSettings.Model, AtChat.MuteSettings.MutedChannel, AtChat.MuteSettings.MutedDiscordGuild, AtChat.MuteSettings.MutedGuild, AtChat.MuteSettings.MutedSlackWorkspace, AtChat.Pages.Admin.AdminChange, AtChat.Pages.Admin.EditedBackendUser, AtChat.Pages.Admin.InitAdminData, AtChat.Pages.Admin.TypeThatIsAlwaysInvalid, AtChat.Pagination.PageStatus, AtChat.Pagination.Pagination, AtChat.PeerToPeer.SharedFile, AtChat.PersonName.PersonName, AtChat.PictureState, AtChat.Ports.RegisterPushSubscription, AtChat.Ports.SubscribeData, AtChat.Ports.SubscribeKeys, AtChat.Postmark.ApiKey, AtChat.Postmark.PostmarkSendResponse, AtChat.Postmark.SendEmailError, AtChat.Protocol.ChannelDataToDecrypt, AtChat.Protocol.ChannelDataToEncrypt, AtChat.Protocol.LocalChange, AtChat.Protocol.LocalMsg, AtChat.Protocol.RepliedToData, AtChat.Protocol.ServerChange, AtChat.Range.Range, AtChat.RichText.Domain, AtChat.RichText.EscapedChar, AtChat.RichText.HasLeadingLineBreak, AtChat.RichText.HeadingLevel, AtChat.RichText.Language, AtChat.RichText.RichText, AtChat.SafeFloat.SafeFloat, AtChat.SecretId.SecretId, AtChat.SessionIdHash.SessionIdHash, AtChat.SetViewing.SetViewing, AtChat.SheepGame.Action, AtChat.SheepGame.ActionWithTime, AtChat.SheepGame.LocalChange, AtChat.SheepGame.Phase, AtChat.SheepGame.ReactionTarget, AtChat.SheepGame.Reactions, AtChat.SheepGame.Shared, AtChat.SheepGame.ValidatedInput, AtChat.SheepGame.ValidatedSetup, AtChat.Slack.HttpError, AtChat.Slack.Id, AtChat.State, AtChat.Sticker.StickerData, AtChat.Sticker.StickerUrl, AtChat.TextEditor.EditChange, AtChat.TextEditor.LocalChange, AtChat.TextEditor.LocalState, AtChat.TextEditor.ServerChange, AtChat.Thread.DiscordFrontendThread, AtChat.Thread.FrontendGenericThread, AtChat.Thread.FrontendThread, AtChat.Thread.LastTypedAt, AtChat.Thread.SlackFrontendThread, AtChat.TimeInMinutes.TimeInMinutes, AtChat.ToBackendLog.ToBackendLog, AtChat.ToBackendLog.ToBackendLogData, AtChat.Types.UiId, AtChat.UInt64.UInt16, AtChat.UInt64.UInt24, AtChat.UInt64.UInt64, AtChat.Url.Protocol, AtChat.Url.Url, AtChat.User.BackendUser, AtChat.User.BackendUserStatus, AtChat.User.DeletedMessageVisibility, AtChat.User.EmailNotifications, AtChat.User.EmbedVisibility, AtChat.User.FrontendCurrentUser, AtChat.User.FrontendUser, AtChat.User.LastDmViewed, AtChat.User.LocalUser, AtChat.User.NotificationLevel, AtChat.UserAgent.Browser, AtChat.UserAgent.Device, AtChat.UserAgent.UserAgent, AtChat.UserColor.UserColor, AtChat.UserSession.ChannelHeaderTab, AtChat.UserSession.DiscordFrontendUser, AtChat.UserSession.FrontendUserSession, AtChat.UserSession.LastViewedGuild, AtChat.UserSession.NotificationMode, AtChat.UserSession.PreviouslyLastViewedMessage, AtChat.UserSession.PushSubscription, AtChat.UserSession.SheepGameQuestion, AtChat.UserSession.SlackFrontendUser, AtChat.UserSession.ToBeFilledInByBackend, AtChat.UserSession.UnreadOverviewData, AtChat.UserSession.UserOptionSection, AtChat.UserSession.UserSession, AtChat.UserSession.ViewDiscordGuildData, AtChat.UserSession.Viewing, AtChat.UserSession.Viewing\_ChannelData, AtChat.UserSession.Viewing\_ChannelThreadData, AtChat.UserSession.Viewing\_DiscordChannelData, AtChat.UserSession.Viewing\_DiscordChannelThreadData, AtChat.UserSession.Viewing\_DiscordDmData, AtChat.UserSession.Viewing\_DmData, AtChat.UserSession.Viewing\_DmThreadData, AtChat.UserSession.Viewing\_SlackChannelData, AtChat.UserSession.Viewing\_SlackChannelThreadData, AtChat.UserSession.Viewing\_SlackDmData, AtChat.UserSession.Viewing\_SlackDmThreadData, AtChat.VisibleMessages.PageRequest, AtChat.VisibleMessages.VisibleMessages, AtChat.WordSpellingGame.Action, AtChat.WordSpellingGame.ActionWithTime, AtChat.WordSpellingGame.AnimatedPlacement, AtChat.WordSpellingGame.IsValid, AtChat.WordSpellingGame.Language, AtChat.WordSpellingGame.Letter, AtChat.WordSpellingGame.LetterOrWildcard, AtChat.WordSpellingGame.LocalChange, AtChat.WordSpellingGame.PlacedWord, AtChat.WordSpellingGame.PlacementResult, AtChat.WordSpellingGame.Player, AtChat.WordSpellingGame.ReactionTarget, AtChat.WordSpellingGame.Reactions, AtChat.WordSpellingGame.Shared, AtChat.WordSpellingGame.ValidatedSetup, AtChat.X25519.Key, AtChat.X25519.PublicKey, AudioFile.AacTrack, Chess.Api.Account, Chess.Api.Challenge, Chess.Api.GameFull, Chess.Api.GameState, Chess.Api.GameSummary, Chess.Api.Player, Chess.Board.Drag, Chess.Board.Layout, Chess.Bot.Job, Chess.Bot.Level, Chess.Computer.Clock, Chess.Computer.Game, Chess.Computer.Model, Chess.Computer.Outcome, Chess.Computer.Thinking, Chess.Connection, Chess.Game, Chess.History.Browsing, Chess.History.Play, Chess.Model, Chess.Rules.Castling, Chess.Rules.Move, Chess.Rules.Piece, Chess.Rules.PieceKind, Chess.Rules.Position, Chess.Rules.Side, Chess.Sounds.Model, Chess.Sounds.Sound, Chess.Stream.Stream, Chess.Types.ComputerId, Chess.Types.UiId, Chess.Waiting, CodeEditor.Document.Search, CodeEditor.Document.SearchOptions, Git.Types.Checkout, Git.Types.Commit, Git.Types.Detail, Git.Types.FileChange, Git.Types.Head, Git.Types.Model, Git.Types.UiId, MediaViewer.Videos.Download, MediaViewer.Videos.Model, MediaViewer.Videos.Video, Mp4.VideoTrack, Nonempty.Nonempty, NonemptyDict.NonemptyDict, NonemptySet.NonemptySet, NonemptyString.NonemptyString, OneOrGreater.OneOrGreater, TypeCheck.Run.RulesJob, Ui.UiState, VideoFile.VideoFile, VideoStream.VideoStreams, WorldMap.Api.Place, WorldMap.Marker, WorldMap.Model, WorldMap.Search, WorldMap.Tile, WorldMap.TileId, WorldMap.TileState, WorldMap.Types.UiId; gone: History.Types.Checkout, History.Types.Commit, History.Types.Detail, History.Types.FileChange, History.Types.Head, History.Types.Model, History.Types.UiId, Lichess.Api.Account, Lichess.Api.Challenge, Lichess.Api.GameFull, Lichess.Api.GameState, Lichess.Api.GameSummary, Lichess.Api.Player, Lichess.Board.Drag, Lichess.Board.Layout, Lichess.Bot.Job, Lichess.Bot.Level, Lichess.Chess.Castling, Lichess.Chess.Move, Lichess.Chess.Piece, Lichess.Chess.PieceKind, Lichess.Chess.Position, Lichess.Chess.Side, Lichess.Computer.Clock, Lichess.Computer.Game, Lichess.Computer.Model, Lichess.Computer.Outcome, Lichess.Computer.Thinking, Lichess.Connection, Lichess.Game, Lichess.History.Browsing, Lichess.History.Play, Lichess.Model, Lichess.Sounds.Model, Lichess.Sounds.Sound, Lichess.Stream.Stream, Lichess.Types.ComputerId, Lichess.Types.UiId, Lichess.Waiting, Map.Api.Place, Map.Marker, Map.Model, Map.Search, Map.Tile, Map.TileId, Map.TileState, Map.Types.UiId).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V59.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 59 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V57.Blogs.Types, Evergreen.V58.Bluesky, Evergreen.V56.Bluesky.Api, Evergreen.V58.Bluesky.Types, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V58.BuildInfo, Evergreen.V57.Calculator, Evergreen.V51.Calculator.Types, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V58.Code.GitHub, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V56.CodeEditor.Declarations, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V54.Compiler.IR.Canonical, Evergreen.V54.Compiler.IR.Canonical.Interface, Evergreen.V54.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V54.Compiler.Parse.Declaration, Evergreen.V29.Data.Map, Evergreen.V57.DebugInfo.Types, Evergreen.V53.Drawing, Evergreen.V51.Editor.Types, Evergreen.V56.Effect, Evergreen.V29.ElmSyntax, Evergreen.V56.Elmboy, Evergreen.V56.Email, Evergreen.V29.Email.Imap, Evergreen.V56.Email.Types, Evergreen.V56.Emoji, Evergreen.V57.GameBoy.Catalogue, Evergreen.V57.GameBoy.Types, Evergreen.V56.HackerNews, Evergreen.V56.HackerNews.Types, Evergreen.V46.HostMessage, Evergreen.V57.Image, Evergreen.V57.ImageCache, Evergreen.V57.Install, Evergreen.V51.Install.Types, Evergreen.V57.Layout, Evergreen.V58.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V56.MidiViewer.Types, Evergreen.V57.ModelViewer, Evergreen.V56.ModelViewer.Types, Evergreen.V56.Mp3, Evergreen.V56.Music.Archive, Evergreen.V56.Music.Types, Evergreen.V56.Network, Evergreen.V29.Network.Ipv4, Evergreen.V56.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V56.News.Types, Evergreen.V52.NonemptyArray, Evergreen.V58.Notifications, Evergreen.V58.Paint, Evergreen.V58.Paint.ColorSpace, Evergreen.V58.Paint.Types, Evergreen.V56.PictureInfo, Evergreen.V57.Reddit, Evergreen.V56.Reddit.Api, Evergreen.V56.Reddit.Types, Evergreen.V57.SavedPictures, Evergreen.V56.Scroll, Evergreen.V57.SoundVolume, Evergreen.V58.SourceCode, Evergreen.V56.Spreadsheet, Evergreen.V56.Spreadsheet.Types, Evergreen.V58.Sprites, Evergreen.V56.StartupSound, Evergreen.V56.Syncthing, Evergreen.V56.Syncthing.Protobuf, Evergreen.V56.Syncthing.Protocol, Evergreen.V56.Syncthing.Types, Evergreen.V57.TicTacToe, Evergreen.V51.TicTacToe.Types, Evergreen.V54.Units, Evergreen.V57.VectorEditor, Evergreen.V49.VectorEditor.Fill, Evergreen.V55.VectorEditor.Types, Evergreen.V56.Weather, Evergreen.V51.Weather.Types, Evergreen.V57.WebViewer.Picture, Evergreen.V56.WebViewer.Types, Evergreen.V56.Wikipedia.Api, Evergreen.V56.Wikipedia.Types.
A function of version 59 can still be called as `Evergreen.V59.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Dict
import Evergreen.V39.TypeCheck.Run
import Evergreen.V52.NonemptyArray
import Evergreen.V54.TypeCheck
import Evergreen.V56.Audio
import Evergreen.V56.AudioFile
import Evergreen.V56.CodeEditor.Document
import Evergreen.V56.Lichess.Bot
import Evergreen.V56.MediaViewer.Types
import Evergreen.V56.Music
import Evergreen.V56.Workers
import Evergreen.V57.Blogs
import Evergreen.V57.Button
import Evergreen.V57.Coord
import Evergreen.V57.Display
import Evergreen.V57.WebViewer
import Evergreen.V57.Wikipedia
import Evergreen.V58.AsciiCollab
import Evergreen.V58.AsciiCollab.Cursor
import Evergreen.V58.AsciiCollab.LocalGrid
import Evergreen.V58.AsciiCollab.Types
import Evergreen.V58.Code
import Evergreen.V58.Code.Types
import Evergreen.V58.CodeEditor
import Evergreen.V58.GameBoy
import Evergreen.V58.Main
import Evergreen.V58.MediaViewer
import Evergreen.V58.PictureZoom
import Evergreen.V58.Sprite
import Evergreen.V58.TextInput
import Evergreen.V58.TextInputMultiline
import Evergreen.V58.Ui
import Evergreen.V58.UiId
import Evergreen.V59.AsciiCollab
import Evergreen.V59.AsciiCollab.Cursor
import Evergreen.V59.AsciiCollab.LocalGrid
import Evergreen.V59.AsciiCollab.Types
import Evergreen.V59.AtChat
import Evergreen.V59.Audio
import Evergreen.V59.AudioFile
import Evergreen.V59.Blogs
import Evergreen.V59.Button
import Evergreen.V59.Chess
import Evergreen.V59.Chess.Bot
import Evergreen.V59.Code
import Evergreen.V59.Code.Types
import Evergreen.V59.CodeEditor
import Evergreen.V59.CodeEditor.Document
import Evergreen.V59.Coord
import Evergreen.V59.Display
import Evergreen.V59.GameBoy
import Evergreen.V59.Git.Types
import Evergreen.V59.Main
import Evergreen.V59.MediaViewer
import Evergreen.V59.MediaViewer.Types
import Evergreen.V59.MsgHistory
import Evergreen.V59.Music
import Evergreen.V59.PictureZoom
import Evergreen.V59.Replay
import Evergreen.V59.Sprite
import Evergreen.V59.TextInput
import Evergreen.V59.TextInputMultiline
import Evergreen.V59.TypeCheck
import Evergreen.V59.TypeCheck.Run
import Evergreen.V59.Ui
import Evergreen.V59.UiId
import Evergreen.V59.VideoStream
import Evergreen.V59.WebViewer
import Evergreen.V59.Wikipedia
import Evergreen.V59.Workers
import Evergreen.V59.WorldMap
import Interned
import LargeData
import Quantity
import SeqDict
import SeqSet


model : Evergreen.V58.Main.Model -> Evergreen.V59.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V58.Main.Model -> Evergreen.V59.Main.Model
migrate_Main_Model old =
    { displays = List.map migrate_Display_Display old.displays
    , appDisplays =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_UiId_App w3_p1_k, w3_p1_v )) (SeqDict.toList old.appDisplays))
    , windowSlots =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_UiId_App w3_p1_k, w3_p1_v )) (SeqDict.toList old.windowSlots))
    , mouse = migrate_Coord_Coord old.mouse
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
    , videoStreams = Evergreen.V59.VideoStream.noStreams

    {- videoStreams is new in version 59 -}
    , typeCheck = migrate_TypeCheck_TypeCheckCache old.typeCheck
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
    , webViewer = migrate_WebViewer_Model old.webViewer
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
    , git = Evergreen.V59.Git.Types.init

    {- git is new in version 59 -}
    , modelViewer = old.modelViewer
    , midiViewer = old.midiViewer
    , screenCapture = Maybe.map migrate_Main_ScreenCapture old.screenCapture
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
    , chess = Evergreen.V59.Chess.init

    {- chess is new in version 59 -}
    , bluesky = old.bluesky
    , blogs = migrate_Blogs_Model old.blogs
    , reddit = old.reddit
    , gameBoy = migrate_GameBoy_Model old.gameBoy
    , worldMap = Evergreen.V59.WorldMap.init

    {- worldMap is new in version 59 -}
    , wikipedia = migrate_Wikipedia_Model old.wikipedia
    , music = migrate_Music_Model old.music
    , spreadsheet = old.spreadsheet
    , syncthing = old.syncthing
    , atChat = Evergreen.V59.AtChat.init

    {- atChat is new in version 59 -}
    , replay = Evergreen.V59.Replay.init
    , msgHistory = Evergreen.V59.MsgHistory.empty
    }


migrate_AsciiCollab_Model : Evergreen.V58.AsciiCollab.Model -> Evergreen.V59.AsciiCollab.Model
migrate_AsciiCollab_Model old =
    { connection = migrate_AsciiCollab_Connection old.connection
    , clientId = old.clientId
    , sessionCookie = old.sessionCookie
    , appVersion = old.appVersion
    , nextSeq = old.nextSeq
    , unacked = old.unacked
    , state = migrate_AsciiCollab_State old.state
    , cursor = migrate_AsciiCollab_Cursor_Cursor old.cursor
    , viewPoint = old.viewPoint
    , zoom = old.zoom
    , tool = migrate_AsciiCollab_Types_Tool old.tool
    , leftButton = Maybe.map migrate_AsciiCollab_Press old.leftButton
    , middleButton = Maybe.map migrate_AsciiCollab_Press old.middleButton
    , lastLeftUp = Maybe.map (\w3_r2 -> { at = w3_r2.at, position = migrate_Coord_Coord w3_r2.position }) old.lastLeftUp
    , hovered = migrate_AsciiCollab_Hovered old.hovered
    , contextMenu =
        Maybe.map
            (\w3_r2 -> { userId = migrate_AsciiCollab_Types_UserId w3_r2.userId, at = migrate_Coord_Coord w3_r2.at })
            old.contextMenu
    , highlightedAt = old.highlightedAt
    , notifyMe = migrate_AsciiCollab_NotifyMe old.notifyMe
    , pendingChanges = List.map migrate_AsciiCollab_Types_LocalChange old.pendingChanges
    , now = old.now
    , lastUndoPoint = old.lastUndoPoint
    , lastSent = old.lastSent
    }


migrate_Blogs_Model : Evergreen.V57.Blogs.Model -> Evergreen.V59.Blogs.Model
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


migrate_Code_Model : Evergreen.V58.Code.Model -> Evergreen.V59.Code.Model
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
    , findOptions = { matchCase = False, wholeWord = False }

    {- findOptions is new in version 59 -}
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
    }


migrate_Coord_Coord : Evergreen.V57.Coord.Coord old_units -> Evergreen.V59.Coord.Coord new_units
migrate_Coord_Coord old =
    (\( w3_t1_0, w3_t1_1 ) -> ( Quantity.unsafe (Quantity.unwrap w3_t1_0), Quantity.unsafe (Quantity.unwrap w3_t1_1) ))
        old


migrate_Display_Display : Evergreen.V57.Display.Display -> Evergreen.V59.Display.Display
migrate_Display_Display old =
    { id = old.id
    , name = old.name
    , position = migrate_Coord_Coord old.position
    , size = migrate_Coord_Coord old.size
    , sizeMm = old.sizeMm
    }


migrate_GameBoy_Model : Evergreen.V58.GameBoy.Model -> Evergreen.V59.GameBoy.Model
migrate_GameBoy_Model old =
    { address = old.address
    , games = List.map migrate_GameBoy_Game old.games
    , playing = Maybe.map migrate_GameBoy_Playing old.playing
    , volume = old.volume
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


migrate_Main_PowerAction : Evergreen.V58.Main.PowerAction -> Evergreen.V59.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V58.Main.PowerOff ->
            Evergreen.V59.Main.PowerOff

        Evergreen.V58.Main.Restart ->
            Evergreen.V59.Main.Restart


migrate_Main_ScreenCapture : Evergreen.V58.Main.ScreenCapture -> Evergreen.V59.Main.ScreenCapture
migrate_Main_ScreenCapture old =
    case old of
        Evergreen.V58.Main.PrintScreenHeld w3_x0 ->
            Evergreen.V59.Main.PrintScreenHeld
                ((\w3_r1 ->
                    { display = migrate_Display_Display w3_r1.display
                    , screenshot = migrate_Ui_Screenshot w3_r1.screenshot
                    , since = w3_r1.since
                    }
                 )
                    w3_x0
                )

        Evergreen.V58.Main.Recording w3_x0 ->
            Evergreen.V59.Main.Recording
                ((\w3_r1 ->
                    { display = migrate_Display_Display w3_r1.display
                    , recording = migrate_Ui_ScreenRecording w3_r1.recording
                    }
                 )
                    w3_x0
                )


migrate_MediaViewer_Item : Evergreen.V58.MediaViewer.Item -> Evergreen.V59.MediaViewer.Item
migrate_MediaViewer_Item old =
    case old of
        Evergreen.V58.MediaViewer.Recording w3_x0 ->
            Evergreen.V59.MediaViewer.Recording (LargeData.migrate w3_x0)

        Evergreen.V58.MediaViewer.SavedPicture w3_x0 ->
            Evergreen.V59.MediaViewer.SavedPicture w3_x0


migrate_MediaViewer_Model : Evergreen.V58.MediaViewer.Model -> Evergreen.V59.MediaViewer.Model
migrate_MediaViewer_Model old =
    { selected = old.selected
    , zoom = old.zoom
    , offset = old.offset
    , isFit = False

    {- isFit is new in version 59 -}
    , dragging = old.dragging
    , deleting = old.deleting
    , position = old.position
    , playingSince = old.playingSince
    , leftOff = SeqDict.empty

    {- leftOff is new in version 59 -}
    , videos = { isOpen = False, address = "", downloads = [], requests = 0, error = "" }

    {- videos is new in version 59 -}
    }


migrate_Music_Model : Evergreen.V56.Music.Model -> Evergreen.V59.Music.Model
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


migrate_PictureZoom_Model : Evergreen.V58.PictureZoom.Model -> Evergreen.V59.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_TypeCheck_TypeCheckCache : Evergreen.V54.TypeCheck.TypeCheckCache -> Evergreen.V59.TypeCheck.TypeCheckCache
migrate_TypeCheck_TypeCheckCache old =
    Evergreen.V59.TypeCheck.emptyCache


migrate_Ui_LazyCache : Evergreen.V58.Ui.LazyCache old_id -> Evergreen.V59.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V59.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V58.Ui.Model old_id -> Evergreen.V59.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState =
        Evergreen.V59.Ui.UiState
            (SeqDict.toList old.uiState
                |> List.map (Tuple.mapBoth migrate_id migrate_Ui_ElementState)
                |> SeqDict.fromList
            )

    {- was SeqDict.SeqDict id Evergreen.V58.Ui.ElementState, is Ui.UiState id -}
    , mouseStill =
        (\w3_r1 -> { at = migrate_Coord_Coord w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_Ui_ElementState : Evergreen.V58.Ui.ElementState -> Evergreen.V59.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V58.Ui.TextInputState w3_x0 ->
            Evergreen.V59.Ui.TextInputState (migrate_TextInput_Model w3_x0)

        Evergreen.V58.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V59.Ui.TextInputMultilineState (migrate_TextInputMultiline_Model w3_x0)

        Evergreen.V58.Ui.CodeEditorState w3_x0 ->
            Evergreen.V59.Ui.CodeEditorState (migrate_CodeEditor_Model w3_x0)

        Evergreen.V58.Ui.ViewportState w3_x0 ->
            Evergreen.V59.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V58.Ui.ButtonState w3_x0 ->
            Evergreen.V59.Ui.ButtonState (migrate_Button_Model w3_x0)


migrate_Ui_Source : Evergreen.V58.Ui.Source -> Evergreen.V59.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_UiId_App : Evergreen.V58.UiId.App -> Evergreen.V59.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V58.UiId.AboutApp ->
            Evergreen.V59.UiId.AboutApp

        Evergreen.V58.UiId.NewsApp ->
            Evergreen.V59.UiId.NewsApp

        Evergreen.V58.UiId.HackerNewsApp ->
            Evergreen.V59.UiId.HackerNewsApp

        Evergreen.V58.UiId.EmailApp ->
            Evergreen.V59.UiId.EmailApp

        Evergreen.V58.UiId.WebViewerApp ->
            Evergreen.V59.UiId.WebViewerApp

        Evergreen.V58.UiId.AsciiCollabApp ->
            Evergreen.V59.UiId.AsciiCollabApp

        Evergreen.V58.UiId.CalculatorApp ->
            Evergreen.V59.UiId.CalculatorApp

        Evergreen.V58.UiId.TicTacToeApp ->
            Evergreen.V59.UiId.TicTacToeApp

        Evergreen.V58.UiId.PaintApp ->
            Evergreen.V59.UiId.PaintApp

        Evergreen.V58.UiId.VectorEditorApp ->
            Evergreen.V59.UiId.VectorEditorApp

        Evergreen.V58.UiId.EditorApp ->
            Evergreen.V59.UiId.EditorApp

        Evergreen.V58.UiId.CodeApp ->
            Evergreen.V59.UiId.CodeApp

        Evergreen.V58.UiId.MediaViewerApp ->
            Evergreen.V59.UiId.MediaViewerApp

        Evergreen.V58.UiId.InstallApp ->
            Evergreen.V59.UiId.InstallApp

        Evergreen.V58.UiId.HistoryApp ->
            Evergreen.V59.UiId.GitApp

        {- HistoryApp is gone in version 59 -}
        Evergreen.V58.UiId.ModelViewerApp ->
            Evergreen.V59.UiId.ModelViewerApp

        Evergreen.V58.UiId.MidiViewerApp ->
            Evergreen.V59.UiId.MidiViewerApp

        Evergreen.V58.UiId.DebugApp ->
            Evergreen.V59.UiId.DebugApp

        Evergreen.V58.UiId.NetworkApp ->
            Evergreen.V59.UiId.NetworkApp

        Evergreen.V58.UiId.WeatherApp ->
            Evergreen.V59.UiId.WeatherApp

        Evergreen.V58.UiId.LichessApp ->
            Evergreen.V59.UiId.ChessApp

        {- LichessApp is gone in version 59 -}
        Evergreen.V58.UiId.BlueskyApp ->
            Evergreen.V59.UiId.BlueskyApp

        Evergreen.V58.UiId.BlogsApp ->
            Evergreen.V59.UiId.BlogsApp

        Evergreen.V58.UiId.RedditApp ->
            Evergreen.V59.UiId.RedditApp

        Evergreen.V58.UiId.GameBoyApp ->
            Evergreen.V59.UiId.GameBoyApp

        Evergreen.V58.UiId.MapApp ->
            Evergreen.V59.UiId.WorldMapApp

        {- MapApp is gone in version 59 -}
        Evergreen.V58.UiId.WikipediaApp ->
            Evergreen.V59.UiId.WikipediaApp

        Evergreen.V58.UiId.MusicApp ->
            Evergreen.V59.UiId.MusicApp

        Evergreen.V58.UiId.SpreadsheetApp ->
            Evergreen.V59.UiId.SpreadsheetApp

        Evergreen.V58.UiId.SyncthingApp ->
            Evergreen.V59.UiId.SyncthingApp


migrate_UiId_UiId : Evergreen.V58.UiId.UiId -> Evergreen.V59.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V58.UiId.DebugInfo w3_x0 ->
            Evergreen.V59.UiId.DebugInfo w3_x0

        Evergreen.V58.UiId.Editor w3_x0 ->
            Evergreen.V59.UiId.Editor w3_x0

        Evergreen.V58.UiId.Weather w3_x0 ->
            Evergreen.V59.UiId.Weather w3_x0

        Evergreen.V58.UiId.PowerOffButton ->
            Evergreen.V59.UiId.PowerOffButton

        Evergreen.V58.UiId.RestartButton ->
            Evergreen.V59.UiId.RestartButton

        Evergreen.V58.UiId.ConfirmPowerButton ->
            Evergreen.V59.UiId.ConfirmPowerButton

        Evergreen.V58.UiId.CancelPowerButton ->
            Evergreen.V59.UiId.CancelPowerButton

        Evergreen.V58.UiId.RetryJobButton w3_x0 ->
            Evergreen.V59.UiId.RetryJobButton w3_x0

        Evergreen.V58.UiId.StopJobButton w3_x0 ->
            Evergreen.V59.UiId.StopJobButton w3_x0

        Evergreen.V58.UiId.NotificationButton w3_x0 ->
            Evergreen.V59.UiId.NotificationButton w3_x0

        Evergreen.V58.UiId.BrightnessDownButton ->
            Evergreen.V59.UiId.BrightnessDownButton

        Evergreen.V58.UiId.BrightnessUpButton ->
            Evergreen.V59.UiId.BrightnessUpButton

        Evergreen.V58.UiId.VolumeDownButton ->
            Evergreen.V59.UiId.VolumeDownButton

        Evergreen.V58.UiId.VolumeUpButton ->
            Evergreen.V59.UiId.VolumeUpButton

        Evergreen.V58.UiId.MuteButton ->
            Evergreen.V59.UiId.MuteButton

        Evergreen.V58.UiId.TestSoundButton ->
            Evergreen.V59.UiId.TestSoundButton

        Evergreen.V58.UiId.Network w3_x0 ->
            Evergreen.V59.UiId.Network w3_x0

        Evergreen.V58.UiId.Calculator w3_x0 ->
            Evergreen.V59.UiId.Calculator w3_x0

        Evergreen.V58.UiId.TicTacToe w3_x0 ->
            Evergreen.V59.UiId.TicTacToe w3_x0

        Evergreen.V58.UiId.Paint w3_x0 ->
            Evergreen.V59.UiId.Paint w3_x0

        Evergreen.V58.UiId.Code w3_x0 ->
            Evergreen.V59.UiId.Code (migrate_Code_Types_UiId w3_x0)

        Evergreen.V58.UiId.News w3_x0 ->
            Evergreen.V59.UiId.News w3_x0

        Evergreen.V58.UiId.HackerNews w3_x0 ->
            Evergreen.V59.UiId.HackerNews w3_x0

        Evergreen.V58.UiId.AsciiCollab w3_x0 ->
            Evergreen.V59.UiId.AsciiCollab (migrate_AsciiCollab_Types_UiId w3_x0)

        Evergreen.V58.UiId.Email w3_x0 ->
            Evergreen.V59.UiId.Email w3_x0

        Evergreen.V58.UiId.WebViewer w3_x0 ->
            Evergreen.V59.UiId.WebViewer w3_x0

        Evergreen.V58.UiId.MediaViewer w3_x0 ->
            Evergreen.V59.UiId.MediaViewer (migrate_MediaViewer_Types_UiId w3_x0)

        Evergreen.V58.UiId.Install w3_x0 ->
            Evergreen.V59.UiId.Install w3_x0

        Evergreen.V58.UiId.History w3_x0 ->
            Evergreen.V59.UiId.TestSoundButton

        {- History is gone in version 59 -}
        Evergreen.V58.UiId.ModelViewer w3_x0 ->
            Evergreen.V59.UiId.ModelViewer w3_x0

        Evergreen.V58.UiId.MidiViewer w3_x0 ->
            Evergreen.V59.UiId.MidiViewer w3_x0

        Evergreen.V58.UiId.VectorEditor w3_x0 ->
            Evergreen.V59.UiId.VectorEditor w3_x0

        Evergreen.V58.UiId.Lichess w3_x0 ->
            Evergreen.V59.UiId.TestSoundButton

        {- Lichess is gone in version 59 -}
        Evergreen.V58.UiId.Bluesky w3_x0 ->
            Evergreen.V59.UiId.Bluesky w3_x0

        Evergreen.V58.UiId.Blogs w3_x0 ->
            Evergreen.V59.UiId.Blogs w3_x0

        Evergreen.V58.UiId.Reddit w3_x0 ->
            Evergreen.V59.UiId.Reddit w3_x0

        Evergreen.V58.UiId.GameBoy w3_x0 ->
            Evergreen.V59.UiId.GameBoy w3_x0

        Evergreen.V58.UiId.Map w3_x0 ->
            Evergreen.V59.UiId.TestSoundButton

        {- Map is gone in version 59 -}
        Evergreen.V58.UiId.Wikipedia w3_x0 ->
            Evergreen.V59.UiId.Wikipedia w3_x0

        Evergreen.V58.UiId.Music w3_x0 ->
            Evergreen.V59.UiId.Music w3_x0

        Evergreen.V58.UiId.Spreadsheet w3_x0 ->
            Evergreen.V59.UiId.Spreadsheet w3_x0

        Evergreen.V58.UiId.Syncthing w3_x0 ->
            Evergreen.V59.UiId.Syncthing w3_x0

        Evergreen.V58.UiId.SaveablePicture w3_x0 ->
            Evergreen.V59.UiId.SaveablePicture w3_x0

        Evergreen.V58.UiId.SavePictureButton w3_x0 ->
            Evergreen.V59.UiId.SavePictureButton w3_x0

        Evergreen.V58.UiId.PictureZoomOverlay ->
            Evergreen.V59.UiId.PictureZoomOverlay

        Evergreen.V58.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V59.UiId.UiSourceMapLine w3_x0

        Evergreen.V58.UiId.Lazy w3_x0 ->
            Evergreen.V59.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V58.UiId.AppListOverlay ->
            Evergreen.V59.UiId.AppListOverlay

        Evergreen.V58.UiId.AppListStart w3_x0 ->
            Evergreen.V59.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V58.UiId.AppListText ->
            Evergreen.V59.UiId.AppListText


migrate_WebViewer_Model : Evergreen.V57.WebViewer.Model -> Evergreen.V59.WebViewer.Model
migrate_WebViewer_Model old =
    { mode = migrate_WebViewer_Mode old.mode
    , page = migrate_WebViewer_Page old.page
    , number = old.number
    , back = List.map migrate_WebViewer_Visit old.back
    , forward = List.map migrate_WebViewer_Visit old.forward
    , requestCount = old.requestCount
    }


migrate_Wikipedia_Model : Evergreen.V57.Wikipedia.Model -> Evergreen.V59.Wikipedia.Model
migrate_Wikipedia_Model old =
    { page = migrate_Wikipedia_Page old.page
    , back = List.map migrate_Wikipedia_Page old.back
    , forward = List.map migrate_Wikipedia_Page old.forward
    , requestCount = old.requestCount
    }


migrate_Workers_Job : Evergreen.V56.Workers.Job -> Evergreen.V59.Workers.Job
migrate_Workers_Job old =
    case old of
        Evergreen.V56.Workers.SelfTest w3_x0 ->
            Evergreen.V59.Workers.SelfTest w3_x0

        Evergreen.V56.Workers.TypeCheck w3_x0 ->
            Evergreen.V59.Workers.TypeCheck (migrate_TypeCheck_Run_Job w3_x0)

        Evergreen.V56.Workers.DecodePicture w3_x0 w3_x1 ->
            Evergreen.V59.Workers.DecodePicture w3_x0 w3_x1

        Evergreen.V56.Workers.StudyPicture w3_x0 ->
            Evergreen.V59.Workers.StudyPicture w3_x0

        Evergreen.V56.Workers.WorkOutChessMove w3_x0 ->
            Evergreen.V59.Workers.WorkOutChessMove
                ((\w3_r1 ->
                    { level = Evergreen.V59.Chess.Bot.Easy
                    , seed = w3_r1.seed
                    , moves = w3_r1.moves
                    , wraps = w3_r1.wraps
                    }
                 )
                    w3_x0
                )


migrate_AsciiCollab_Connection : Evergreen.V58.AsciiCollab.Connection -> Evergreen.V59.AsciiCollab.Connection
migrate_AsciiCollab_Connection old =
    case old of
        Evergreen.V58.AsciiCollab.Disconnected w3_x0 ->
            Evergreen.V59.AsciiCollab.Disconnected w3_x0

        Evergreen.V58.AsciiCollab.WaitingForId ->
            Evergreen.V59.AsciiCollab.WaitingForId

        Evergreen.V58.AsciiCollab.Connecting ->
            Evergreen.V59.AsciiCollab.Connecting

        Evergreen.V58.AsciiCollab.Connected ->
            Evergreen.V59.AsciiCollab.Connected


migrate_AsciiCollab_Hovered : Evergreen.V58.AsciiCollab.Hovered -> Evergreen.V59.AsciiCollab.Hovered
migrate_AsciiCollab_Hovered old =
    case old of
        Evergreen.V58.AsciiCollab.HoveringNothing ->
            Evergreen.V59.AsciiCollab.HoveringNothing

        Evergreen.V58.AsciiCollab.HoveringGrid w3_x0 ->
            Evergreen.V59.AsciiCollab.HoveringGrid (migrate_Coord_Coord w3_x0)

        Evergreen.V58.AsciiCollab.HoveringUser w3_x0 ->
            Evergreen.V59.AsciiCollab.HoveringUser (migrate_AsciiCollab_Types_UserId w3_x0)


migrate_AsciiCollab_NotifyMe : Evergreen.V58.AsciiCollab.NotifyMe -> Evergreen.V59.AsciiCollab.NotifyMe
migrate_AsciiCollab_NotifyMe old =
    case old of
        Evergreen.V58.AsciiCollab.NotShown ->
            Evergreen.V59.AsciiCollab.NotShown

        Evergreen.V58.AsciiCollab.Form w3_x0 ->
            Evergreen.V59.AsciiCollab.Form
                ((\w3_r1 ->
                    { status = migrate_AsciiCollab_SubmitStatus w3_r1.status
                    , email = w3_r1.email
                    , frequency = Maybe.map migrate_AsciiCollab_Types_Frequency w3_r1.frequency
                    }
                 )
                    w3_x0
                )

        Evergreen.V58.AsciiCollab.Confirmed ->
            Evergreen.V59.AsciiCollab.Confirmed

        Evergreen.V58.AsciiCollab.SubmitFailed ->
            Evergreen.V59.AsciiCollab.SubmitFailed


migrate_AsciiCollab_Press : Evergreen.V58.AsciiCollab.Press -> Evergreen.V59.AsciiCollab.Press
migrate_AsciiCollab_Press old =
    { start = migrate_Coord_Coord old.start
    , startCharacter = migrate_Coord_Coord old.startCharacter
    , current = migrate_Coord_Coord old.current
    }


migrate_AsciiCollab_State : Evergreen.V58.AsciiCollab.State -> Evergreen.V59.AsciiCollab.State
migrate_AsciiCollab_State old =
    case old of
        Evergreen.V58.AsciiCollab.NotLoaded ->
            Evergreen.V59.AsciiCollab.NotLoaded

        Evergreen.V58.AsciiCollab.Loaded w3_x0 ->
            Evergreen.V59.AsciiCollab.Loaded (migrate_AsciiCollab_LocalGrid_LocalModel w3_x0)


migrate_AsciiCollab_Cursor_Cursor : Evergreen.V58.AsciiCollab.Cursor.Cursor -> Evergreen.V59.AsciiCollab.Cursor.Cursor
migrate_AsciiCollab_Cursor_Cursor old =
    { position = migrate_Coord_Coord old.position
    , startingColumn = old.startingColumn
    , size = migrate_Coord_Coord old.size
    }


migrate_AsciiCollab_Types_LocalChange :
    Evergreen.V58.AsciiCollab.Types.LocalChange
    -> Evergreen.V59.AsciiCollab.Types.LocalChange
migrate_AsciiCollab_Types_LocalChange old =
    case old of
        Evergreen.V58.AsciiCollab.Types.LocalGridChange w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.LocalGridChange (migrate_AsciiCollab_Types_LocalGridChangeData w3_x0)

        Evergreen.V58.AsciiCollab.Types.LocalUndo ->
            Evergreen.V59.AsciiCollab.Types.LocalUndo

        Evergreen.V58.AsciiCollab.Types.LocalRedo ->
            Evergreen.V59.AsciiCollab.Types.LocalRedo

        Evergreen.V58.AsciiCollab.Types.LocalAddUndo ->
            Evergreen.V59.AsciiCollab.Types.LocalAddUndo

        Evergreen.V58.AsciiCollab.Types.LocalHideUser w3_x0 w3_x1 ->
            Evergreen.V59.AsciiCollab.Types.LocalHideUser
                (migrate_AsciiCollab_Types_UserId w3_x0)
                (migrate_Coord_Coord w3_x1)

        Evergreen.V58.AsciiCollab.Types.LocalUnhideUser w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.LocalUnhideUser (migrate_AsciiCollab_Types_UserId w3_x0)

        Evergreen.V58.AsciiCollab.Types.LocalToggleUserVisibilityForAll w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.LocalToggleUserVisibilityForAll (migrate_AsciiCollab_Types_UserId w3_x0)


migrate_AsciiCollab_Types_Tool : Evergreen.V58.AsciiCollab.Types.Tool -> Evergreen.V59.AsciiCollab.Types.Tool
migrate_AsciiCollab_Types_Tool old =
    case old of
        Evergreen.V58.AsciiCollab.Types.DragTool ->
            Evergreen.V59.AsciiCollab.Types.DragTool

        Evergreen.V58.AsciiCollab.Types.SelectTool ->
            Evergreen.V59.AsciiCollab.Types.SelectTool

        Evergreen.V58.AsciiCollab.Types.HighlightTool ->
            Evergreen.V59.AsciiCollab.Types.HighlightTool


migrate_AsciiCollab_Types_UserId : Evergreen.V58.AsciiCollab.Types.UserId -> Evergreen.V59.AsciiCollab.Types.UserId
migrate_AsciiCollab_Types_UserId old =
    case old of
        Evergreen.V58.AsciiCollab.Types.UserId w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.UserId w3_x0


migrate_Blogs_Blog : Evergreen.V57.Blogs.Blog -> Evergreen.V59.Blogs.Blog
migrate_Blogs_Blog old =
    { title = old.title
    , source = old.source
    }


migrate_Blogs_BlogState : Evergreen.V57.Blogs.BlogState -> Evergreen.V59.Blogs.BlogState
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


migrate_Blogs_Page : Evergreen.V57.Blogs.Page -> Evergreen.V59.Blogs.Page
migrate_Blogs_Page old =
    case old of
        Evergreen.V57.Blogs.BlogsPage ->
            Evergreen.V59.Blogs.BlogsPage

        Evergreen.V57.Blogs.SearchPage ->
            Evergreen.V59.Blogs.SearchPage

        Evergreen.V57.Blogs.PostsPage ->
            Evergreen.V59.Blogs.PostsPage

        Evergreen.V57.Blogs.PostPage ->
            Evergreen.V59.Blogs.PostPage


migrate_Blogs_PostState : Evergreen.V57.Blogs.PostState -> Evergreen.V59.Blogs.PostState
migrate_Blogs_PostState old =
    { number = old.number
    , source = old.source
    , key = old.key
    , post = old.post
    , body = migrate_Blogs_BodyState old.body
    , comments = migrate_Blogs_CommentsState old.comments
    }


migrate_Blogs_SearchState : Evergreen.V57.Blogs.SearchState -> Evergreen.V59.Blogs.SearchState
migrate_Blogs_SearchState old =
    { number = old.number
    , query = old.query
    , substack = migrate_Blogs_SearchPart old.substack
    , medium = migrate_Blogs_SearchPart old.medium
    }


migrate_Code_Types_Actions : Evergreen.V58.Code.Types.Actions -> Evergreen.V59.Code.Types.Actions
migrate_Code_Types_Actions old =
    { module_ = old.module_
    , declaration = old.declaration
    , unannotated = old.unannotated
    , step = migrate_Code_Types_ActionsStep old.step
    }


migrate_Code_Types_BuildStatus : Evergreen.V58.Code.Types.BuildStatus -> Evergreen.V59.Code.Types.BuildStatus
migrate_Code_Types_BuildStatus old =
    case old of
        Evergreen.V58.Code.Types.BuildRunning w3_x0 ->
            Evergreen.V59.Code.Types.BuildRunning w3_x0

        Evergreen.V58.Code.Types.BuildFailed w3_x0 w3_x1 ->
            Evergreen.V59.Code.Types.BuildFailed w3_x0 w3_x1

        Evergreen.V58.Code.Types.Built w3_x0 ->
            Evergreen.V59.Code.Types.Built w3_x0


migrate_Code_Types_Git : Evergreen.V58.Code.Types.Git -> Evergreen.V59.Code.Types.Git
migrate_Code_Types_Git old =
    { status = migrate_Code_Types_GitStatus old.status
    , requests = old.requests
    }


migrate_Code_Types_Head : Evergreen.V58.Code.Types.Head -> Evergreen.V59.Code.Types.Head
migrate_Code_Types_Head old =
    { commit = old.commit
    , branch = old.branch
    , files = old.files
    }


migrate_Code_Types_Place : Evergreen.V58.Code.Types.Place -> Evergreen.V59.Code.Types.Place
migrate_Code_Types_Place old =
    { module_ = old.module_
    , position = old.position
    , line = old.line
    }


migrate_Code_Types_Stash : Evergreen.V58.Code.Types.Stash -> Evergreen.V59.Code.Types.Stash
migrate_Code_Types_Stash old =
    { id = old.id
    , commit = old.commit
    , branch = old.branch
    , saved = old.saved
    , removed = old.removed
    , base = old.base
    , baseKnown = old.baseKnown
    , reason = old.reason
    }


migrate_Code_Types_UsageList : Evergreen.V58.Code.Types.UsageList -> Evergreen.V59.Code.Types.UsageList
migrate_Code_Types_UsageList old =
    { module_ = old.module_
    , name = old.name
    , found = old.found
    }


migrate_GameBoy_Catalogue : Evergreen.V58.GameBoy.Catalogue -> Evergreen.V59.GameBoy.Catalogue
migrate_GameBoy_Catalogue old =
    case old of
        Evergreen.V58.GameBoy.NotLoaded ->
            Evergreen.V59.GameBoy.NotLoaded

        Evergreen.V58.GameBoy.LoadingPage w3_x0 w3_x1 ->
            Evergreen.V59.GameBoy.LoadingPage w3_x0 w3_x1

        Evergreen.V58.GameBoy.Loaded w3_x0 ->
            Evergreen.V59.GameBoy.Loaded w3_x0

        Evergreen.V58.GameBoy.LoadFailed w3_x0 ->
            Evergreen.V59.GameBoy.LoadFailed w3_x0


migrate_GameBoy_Download : Evergreen.V58.GameBoy.Download -> Evergreen.V59.GameBoy.Download
migrate_GameBoy_Download old =
    { number = old.number
    , title = old.title
    , address = old.address
    }


migrate_GameBoy_Game : Evergreen.V58.GameBoy.Game -> Evergreen.V59.GameBoy.Game
migrate_GameBoy_Game old =
    { title = old.title
    , address = old.address
    , rom = old.rom
    , machine = Maybe.map migrate_GameBoy_Machine old.machine
    }


migrate_GameBoy_Notice : Evergreen.V58.GameBoy.Notice -> Evergreen.V59.GameBoy.Notice
migrate_GameBoy_Notice old =
    case old of
        Evergreen.V58.GameBoy.NoNotice ->
            Evergreen.V59.GameBoy.NoNotice

        Evergreen.V58.GameBoy.Problem w3_x0 ->
            Evergreen.V59.GameBoy.Problem w3_x0

        Evergreen.V58.GameBoy.Downloaded w3_x0 ->
            Evergreen.V59.GameBoy.Downloaded w3_x0


migrate_GameBoy_PictureEntry : Evergreen.V58.GameBoy.PictureEntry -> Evergreen.V59.GameBoy.PictureEntry
migrate_GameBoy_PictureEntry old =
    { number = old.number
    , state = migrate_GameBoy_PictureState old.state
    }


migrate_GameBoy_Playing : Evergreen.V58.GameBoy.Playing -> Evergreen.V59.GameBoy.Playing
migrate_GameBoy_Playing old =
    { game = migrate_GameBoy_Game old.game
    , machine = migrate_GameBoy_Machine old.machine
    , isPaused = old.isPaused
    , screen = Maybe.map migrate_GameBoy_Picture old.screen
    , cyclesLeft = old.cyclesLeft
    , samples = old.samples
    , sounds = List.map migrate_GameBoy_SoundChunk old.sounds
    }


migrate_GameBoy_Search : Evergreen.V58.GameBoy.Search -> Evergreen.V59.GameBoy.Search
migrate_GameBoy_Search old =
    { title = old.title
    , author = old.author
    }


migrate_Ui_ScreenRecording : Evergreen.V58.Ui.ScreenRecording -> Evergreen.V59.Ui.ScreenRecording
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


migrate_Ui_Screenshot : Evergreen.V58.Ui.Screenshot -> Evergreen.V59.Ui.Screenshot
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


migrate_Music_Download : Evergreen.V56.Music.Download -> Evergreen.V59.Music.Download
migrate_Music_Download old =
    { number = old.number
    , title = old.title
    , artist = old.artist
    , licence = old.licence
    , url = old.url
    }


migrate_Music_Playback : Evergreen.V56.Music.Playback -> Evergreen.V59.Music.Playback
migrate_Music_Playback old =
    { from = old.from
    , position = Quantity.unsafe (Quantity.unwrap old.position)
    , since = old.since
    }


migrate_Music_Screen : Evergreen.V56.Music.Screen -> Evergreen.V59.Music.Screen
migrate_Music_Screen old =
    case old of
        Evergreen.V56.Music.LibraryScreen ->
            Evergreen.V59.Music.LibraryScreen

        Evergreen.V56.Music.FindScreen ->
            Evergreen.V59.Music.FindScreen


migrate_Music_Song : Evergreen.V56.Music.Song -> Evergreen.V59.Music.Song
migrate_Music_Song old =
    { id = old.id
    , title = old.title
    , artist = old.artist
    , licence = old.licence
    , url = old.url
    , file = migrate_AudioFile_AudioFile old.file
    }


migrate_PictureZoom_Zoom : Evergreen.V58.PictureZoom.Zoom -> Evergreen.V59.PictureZoom.Zoom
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


migrate_AsciiCollab_Types_UiId : Evergreen.V58.AsciiCollab.Types.UiId -> Evergreen.V59.AsciiCollab.Types.UiId
migrate_AsciiCollab_Types_UiId old =
    case old of
        Evergreen.V58.AsciiCollab.Types.GridArea ->
            Evergreen.V59.AsciiCollab.Types.GridArea

        Evergreen.V58.AsciiCollab.Types.ZoomButton w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.ZoomButton w3_x0

        Evergreen.V58.AsciiCollab.Types.ToolButton w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.ToolButton (migrate_AsciiCollab_Types_Tool w3_x0)

        Evergreen.V58.AsciiCollab.Types.UndoButton ->
            Evergreen.V59.AsciiCollab.Types.UndoButton

        Evergreen.V58.AsciiCollab.Types.RedoButton ->
            Evergreen.V59.AsciiCollab.Types.RedoButton

        Evergreen.V58.AsciiCollab.Types.CopyButton ->
            Evergreen.V59.AsciiCollab.Types.CopyButton

        Evergreen.V58.AsciiCollab.Types.CutButton ->
            Evergreen.V59.AsciiCollab.Types.CutButton

        Evergreen.V58.AsciiCollab.Types.YouTag ->
            Evergreen.V59.AsciiCollab.Types.YouTag

        Evergreen.V58.AsciiCollab.Types.UnhideButton w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.UnhideButton (migrate_AsciiCollab_Types_UserId w3_x0)

        Evergreen.V58.AsciiCollab.Types.HideButton w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.HideButton
                ((\w3_r1 ->
                    { userId = migrate_AsciiCollab_Types_UserId w3_r1.userId, at = migrate_Coord_Coord w3_r1.at }
                 )
                    w3_x0
                )

        Evergreen.V58.AsciiCollab.Types.NotifyBackdrop ->
            Evergreen.V59.AsciiCollab.Types.NotifyBackdrop

        Evergreen.V58.AsciiCollab.Types.NotifyForm ->
            Evergreen.V59.AsciiCollab.Types.NotifyForm

        Evergreen.V58.AsciiCollab.Types.EmailInput ->
            Evergreen.V59.AsciiCollab.Types.EmailInput

        Evergreen.V58.AsciiCollab.Types.FrequencyButton w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.FrequencyButton (migrate_AsciiCollab_Types_Frequency w3_x0)

        Evergreen.V58.AsciiCollab.Types.SubmitButton ->
            Evergreen.V59.AsciiCollab.Types.SubmitButton

        Evergreen.V58.AsciiCollab.Types.CancelButton ->
            Evergreen.V59.AsciiCollab.Types.CancelButton


migrate_Code_Types_UiId : Evergreen.V58.Code.Types.UiId -> Evergreen.V59.Code.Types.UiId
migrate_Code_Types_UiId old =
    case old of
        Evergreen.V58.Code.Types.Window ->
            Evergreen.V59.Code.Types.Window

        Evergreen.V58.Code.Types.Input ->
            Evergreen.V59.Code.Types.Input

        Evergreen.V58.Code.Types.ModulesViewport ->
            Evergreen.V59.Code.Types.ModulesViewport

        Evergreen.V58.Code.Types.ModulesButton ->
            Evergreen.V59.Code.Types.ModulesButton

        Evergreen.V58.Code.Types.ModulesPanel ->
            Evergreen.V59.Code.Types.ModulesPanel

        Evergreen.V58.Code.Types.ModuleSearchInput ->
            Evergreen.V59.Code.Types.ModuleSearchInput

        Evergreen.V58.Code.Types.ModuleButton w3_x0 ->
            Evergreen.V59.Code.Types.ModuleButton w3_x0

        Evergreen.V58.Code.Types.SaveButton ->
            Evergreen.V59.Code.Types.SaveButton

        Evergreen.V58.Code.Types.RevertButton ->
            Evergreen.V59.Code.Types.RevertButton

        Evergreen.V58.Code.Types.BuildButton ->
            Evergreen.V59.Code.Types.BuildButton

        Evergreen.V58.Code.Types.DeployedButton ->
            Evergreen.V59.Code.Types.DeployedButton

        Evergreen.V58.Code.Types.ErrorsCloseButton ->
            Evergreen.V59.Code.Types.ErrorsCloseButton

        Evergreen.V58.Code.Types.ErrorsViewport ->
            Evergreen.V59.Code.Types.ErrorsViewport

        Evergreen.V58.Code.Types.CommitButton ->
            Evergreen.V59.Code.Types.CommitButton

        Evergreen.V58.Code.Types.CommitCloseButton ->
            Evergreen.V59.Code.Types.CommitCloseButton

        Evergreen.V58.Code.Types.CommitViewport ->
            Evergreen.V59.Code.Types.CommitViewport

        Evergreen.V58.Code.Types.TokenInput ->
            Evergreen.V59.Code.Types.TokenInput

        Evergreen.V58.Code.Types.MessageInput ->
            Evergreen.V59.Code.Types.MessageInput

        Evergreen.V58.Code.Types.PushButton ->
            Evergreen.V59.Code.Types.PushButton

        Evergreen.V58.Code.Types.FindInput ->
            Evergreen.V59.Code.Types.FindInput

        Evergreen.V58.Code.Types.ReplaceInput ->
            Evergreen.V59.Code.Types.ReplaceInput

        Evergreen.V58.Code.Types.FindPreviousButton ->
            Evergreen.V59.Code.Types.FindPreviousButton

        Evergreen.V58.Code.Types.FindNextButton ->
            Evergreen.V59.Code.Types.FindNextButton

        Evergreen.V58.Code.Types.ReplaceButton ->
            Evergreen.V59.Code.Types.ReplaceButton

        Evergreen.V58.Code.Types.ReplaceAllButton ->
            Evergreen.V59.Code.Types.ReplaceAllButton

        Evergreen.V58.Code.Types.FindCloseButton ->
            Evergreen.V59.Code.Types.FindCloseButton

        Evergreen.V58.Code.Types.UsagesViewport ->
            Evergreen.V59.Code.Types.UsagesViewport

        Evergreen.V58.Code.Types.UsageButton w3_x0 ->
            Evergreen.V59.Code.Types.UsageButton w3_x0

        Evergreen.V58.Code.Types.UsagesCloseButton ->
            Evergreen.V59.Code.Types.UsagesCloseButton

        Evergreen.V58.Code.Types.ProblemsViewport ->
            Evergreen.V59.Code.Types.ProblemsViewport

        Evergreen.V58.Code.Types.NextProblem ->
            Evergreen.V59.Code.Types.NextProblem

        Evergreen.V58.Code.Types.ActionButton w3_x0 ->
            Evergreen.V59.Code.Types.ActionButton w3_x0

        Evergreen.V58.Code.Types.MoveTargetInput ->
            Evergreen.V59.Code.Types.MoveTargetInput

        Evergreen.V58.Code.Types.MoveTargetButton w3_x0 ->
            Evergreen.V59.Code.Types.MoveTargetButton w3_x0

        Evergreen.V58.Code.Types.RenameInput ->
            Evergreen.V59.Code.Types.RenameInput

        Evergreen.V58.Code.Types.NewAppButton ->
            Evergreen.V59.Code.Types.NewAppButton

        Evergreen.V58.Code.Types.NewAppViewport ->
            Evergreen.V59.Code.Types.NewAppViewport

        Evergreen.V58.Code.Types.NewAppInput ->
            Evergreen.V59.Code.Types.NewAppInput

        Evergreen.V58.Code.Types.NewAppCreateButton ->
            Evergreen.V59.Code.Types.NewAppCreateButton

        Evergreen.V58.Code.Types.NewAppCloseButton ->
            Evergreen.V59.Code.Types.NewAppCloseButton


migrate_MediaViewer_Types_UiId : Evergreen.V56.MediaViewer.Types.UiId -> Evergreen.V59.MediaViewer.Types.UiId
migrate_MediaViewer_Types_UiId old =
    case old of
        Evergreen.V56.MediaViewer.Types.PreviewList ->
            Evergreen.V59.MediaViewer.Types.PreviewList

        Evergreen.V56.MediaViewer.Types.Preview w3_x0 ->
            Evergreen.V59.MediaViewer.Types.Preview w3_x0

        Evergreen.V56.MediaViewer.Types.ImageArea ->
            Evergreen.V59.MediaViewer.Types.ImageArea

        Evergreen.V56.MediaViewer.Types.ZoomInButton ->
            Evergreen.V59.MediaViewer.Types.ZoomInButton

        Evergreen.V56.MediaViewer.Types.ZoomOutButton ->
            Evergreen.V59.MediaViewer.Types.ZoomOutButton

        Evergreen.V56.MediaViewer.Types.ActualSizeButton ->
            Evergreen.V59.MediaViewer.Types.ActualSizeButton

        Evergreen.V56.MediaViewer.Types.FitButton ->
            Evergreen.V59.MediaViewer.Types.FitButton

        Evergreen.V56.MediaViewer.Types.DeleteButton ->
            Evergreen.V59.MediaViewer.Types.DeleteButton

        Evergreen.V56.MediaViewer.Types.PlayButton ->
            Evergreen.V59.MediaViewer.Types.PlayButton

        Evergreen.V56.MediaViewer.Types.SeekBar ->
            Evergreen.V59.MediaViewer.Types.SeekBar

        Evergreen.V56.MediaViewer.Types.DetailsViewport ->
            Evergreen.V59.MediaViewer.Types.DetailsViewport

        Evergreen.V56.MediaViewer.Types.MapButton ->
            Evergreen.V59.MediaViewer.Types.MapButton


migrate_UiId_LazyKey : Evergreen.V58.UiId.LazyKey -> Evergreen.V59.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V58.UiId.Restored ->
            Evergreen.V59.UiId.Restored


migrate_WebViewer_Mode : Evergreen.V57.WebViewer.Mode -> Evergreen.V59.WebViewer.Mode
migrate_WebViewer_Mode old =
    case old of
        Evergreen.V57.WebViewer.ArticleMode ->
            Evergreen.V59.WebViewer.ArticleMode

        Evergreen.V57.WebViewer.TextMode ->
            Evergreen.V59.WebViewer.TextMode

        Evergreen.V57.WebViewer.HtmlMode ->
            Evergreen.V59.WebViewer.HtmlMode


migrate_WebViewer_Page : Evergreen.V57.WebViewer.Page -> Evergreen.V59.WebViewer.Page
migrate_WebViewer_Page old =
    case old of
        Evergreen.V57.WebViewer.NoPage ->
            Evergreen.V59.WebViewer.NoPage

        Evergreen.V57.WebViewer.Loading w3_x0 ->
            Evergreen.V59.WebViewer.Loading w3_x0

        Evergreen.V57.WebViewer.Loaded w3_x0 ->
            Evergreen.V59.WebViewer.Loaded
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

        Evergreen.V57.WebViewer.SoundPage w3_x0 ->
            Evergreen.V59.WebViewer.SoundPage (migrate_WebViewer_Sound w3_x0)

        Evergreen.V57.WebViewer.Failed w3_x0 ->
            Evergreen.V59.WebViewer.Failed w3_x0

        Evergreen.V57.WebViewer.Forgotten w3_x0 ->
            Evergreen.V59.WebViewer.Forgotten w3_x0


migrate_WebViewer_Visit : Evergreen.V57.WebViewer.Visit -> Evergreen.V59.WebViewer.Visit
migrate_WebViewer_Visit old =
    { number = old.number
    , page = migrate_WebViewer_Page old.page
    }


migrate_Wikipedia_Page : Evergreen.V57.Wikipedia.Page -> Evergreen.V59.Wikipedia.Page
migrate_Wikipedia_Page old =
    { number = old.number
    , address = migrate_Wikipedia_Address old.address
    , state = migrate_Wikipedia_PageState old.state
    }


migrate_TypeCheck_Run_Job : Evergreen.V39.TypeCheck.Run.Job -> Evergreen.V59.TypeCheck.Run.Job
migrate_TypeCheck_Run_Job old =
    { text = old.text
    , imports = old.imports
    , fields = old.fields
    }


migrate_AsciiCollab_SubmitStatus : Evergreen.V58.AsciiCollab.SubmitStatus -> Evergreen.V59.AsciiCollab.SubmitStatus
migrate_AsciiCollab_SubmitStatus old =
    case old of
        Evergreen.V58.AsciiCollab.Editing ->
            Evergreen.V59.AsciiCollab.Editing

        Evergreen.V58.AsciiCollab.EditingWithError ->
            Evergreen.V59.AsciiCollab.EditingWithError

        Evergreen.V58.AsciiCollab.SendingToBackend ->
            Evergreen.V59.AsciiCollab.SendingToBackend

        Evergreen.V58.AsciiCollab.WaitingOnConfirmation ->
            Evergreen.V59.AsciiCollab.WaitingOnConfirmation


migrate_AsciiCollab_Types_Frequency :
    Evergreen.V58.AsciiCollab.Types.Frequency
    -> Evergreen.V59.AsciiCollab.Types.Frequency
migrate_AsciiCollab_Types_Frequency old =
    case old of
        Evergreen.V58.AsciiCollab.Types.Every3Hours ->
            Evergreen.V59.AsciiCollab.Types.Every3Hours

        Evergreen.V58.AsciiCollab.Types.Every12Hours ->
            Evergreen.V59.AsciiCollab.Types.Every12Hours

        Evergreen.V58.AsciiCollab.Types.Daily ->
            Evergreen.V59.AsciiCollab.Types.Daily

        Evergreen.V58.AsciiCollab.Types.Weekly ->
            Evergreen.V59.AsciiCollab.Types.Weekly

        Evergreen.V58.AsciiCollab.Types.Monthly ->
            Evergreen.V59.AsciiCollab.Types.Monthly


migrate_AsciiCollab_LocalGrid_LocalModel :
    Evergreen.V58.AsciiCollab.LocalGrid.LocalModel
    -> Evergreen.V59.AsciiCollab.LocalGrid.LocalModel
migrate_AsciiCollab_LocalGrid_LocalModel old =
    { localMsgs = List.map migrate_AsciiCollab_Types_Change old.localMsgs
    , localModel = migrate_AsciiCollab_LocalGrid_LocalGrid old.localModel
    , model = migrate_AsciiCollab_LocalGrid_LocalGrid old.model
    }


migrate_AsciiCollab_Types_LocalGridChangeData :
    Evergreen.V58.AsciiCollab.Types.LocalGridChangeData
    -> Evergreen.V59.AsciiCollab.Types.LocalGridChangeData
migrate_AsciiCollab_Types_LocalGridChangeData old =
    { cellPosition = migrate_Coord_Coord old.cellPosition
    , localPosition = old.localPosition
    , change = migrate_AsciiCollab_Types_Nonempty migrate_AsciiCollab_Types_Ascii old.change
    }


migrate_Blogs_ListState : Evergreen.V57.Blogs.ListState -> Evergreen.V59.Blogs.ListState
migrate_Blogs_ListState old =
    case old of
        Evergreen.V57.Blogs.ListLoading ->
            Evergreen.V59.Blogs.ListLoading

        Evergreen.V57.Blogs.ListLoaded ->
            Evergreen.V59.Blogs.ListLoaded

        Evergreen.V57.Blogs.ListFailed w3_x0 ->
            Evergreen.V59.Blogs.ListFailed w3_x0


migrate_Blogs_BodyState : Evergreen.V57.Blogs.BodyState -> Evergreen.V59.Blogs.BodyState
migrate_Blogs_BodyState old =
    case old of
        Evergreen.V57.Blogs.BodyLoading ->
            Evergreen.V59.Blogs.BodyLoading

        Evergreen.V57.Blogs.BodyLoaded w3_x0 ->
            Evergreen.V59.Blogs.BodyLoaded (migrate_Blogs_Content w3_x0)

        Evergreen.V57.Blogs.BodyFailed w3_x0 ->
            Evergreen.V59.Blogs.BodyFailed w3_x0


migrate_Blogs_CommentsState : Evergreen.V57.Blogs.CommentsState -> Evergreen.V59.Blogs.CommentsState
migrate_Blogs_CommentsState old =
    case old of
        Evergreen.V57.Blogs.CommentsLoading ->
            Evergreen.V59.Blogs.CommentsLoading

        Evergreen.V57.Blogs.CommentsLoaded w3_x0 ->
            Evergreen.V59.Blogs.CommentsLoaded w3_x0

        Evergreen.V57.Blogs.CommentsUnavailable w3_x0 ->
            Evergreen.V59.Blogs.CommentsUnavailable w3_x0


migrate_Blogs_SearchPart : Evergreen.V57.Blogs.SearchPart -> Evergreen.V59.Blogs.SearchPart
migrate_Blogs_SearchPart old =
    case old of
        Evergreen.V57.Blogs.SearchLoading ->
            Evergreen.V59.Blogs.SearchLoading

        Evergreen.V57.Blogs.SearchLoaded w3_x0 ->
            Evergreen.V59.Blogs.SearchLoaded w3_x0

        Evergreen.V57.Blogs.SearchFailed w3_x0 ->
            Evergreen.V59.Blogs.SearchFailed w3_x0


migrate_Code_Types_ActionsStep : Evergreen.V58.Code.Types.ActionsStep -> Evergreen.V59.Code.Types.ActionsStep
migrate_Code_Types_ActionsStep old =
    case old of
        Evergreen.V58.Code.Types.ChoosingAction w3_x0 ->
            Evergreen.V59.Code.Types.ChoosingAction w3_x0

        Evergreen.V58.Code.Types.ChoosingModule w3_x0 w3_x1 ->
            Evergreen.V59.Code.Types.ChoosingModule w3_x0 w3_x1

        Evergreen.V58.Code.Types.Renaming ->
            Evergreen.V59.Code.Types.Renaming

        Evergreen.V58.Code.Types.ActionMessage w3_x0 w3_x1 ->
            Evergreen.V59.Code.Types.ActionMessage w3_x0 w3_x1


migrate_Code_Types_GitStatus : Evergreen.V58.Code.Types.GitStatus -> Evergreen.V59.Code.Types.GitStatus
migrate_Code_Types_GitStatus old =
    case old of
        Evergreen.V58.Code.Types.GitIdle ->
            Evergreen.V59.Code.Types.GitIdle

        Evergreen.V58.Code.Types.GitWorking w3_x0 ->
            Evergreen.V59.Code.Types.GitWorking (migrate_Code_Types_GitWork w3_x0)

        Evergreen.V58.Code.Types.GitPushed w3_x0 w3_x1 ->
            Evergreen.V59.Code.Types.GitPushed w3_x0 w3_x1

        Evergreen.V58.Code.Types.GitFailed w3_x0 w3_x1 ->
            Evergreen.V59.Code.Types.GitFailed w3_x0 w3_x1


migrate_GameBoy_Machine : Evergreen.V58.GameBoy.Machine -> Evergreen.V59.GameBoy.Machine
migrate_GameBoy_Machine old =
    old


migrate_GameBoy_PictureState : Evergreen.V58.GameBoy.PictureState -> Evergreen.V59.GameBoy.PictureState
migrate_GameBoy_PictureState old =
    case old of
        Evergreen.V58.GameBoy.PictureLoading ->
            Evergreen.V59.GameBoy.PictureLoading

        Evergreen.V58.GameBoy.PictureLoaded w3_x0 ->
            Evergreen.V59.GameBoy.PictureLoaded w3_x0

        Evergreen.V58.GameBoy.PictureFailed ->
            Evergreen.V59.GameBoy.PictureFailed


migrate_GameBoy_Picture : Evergreen.V58.GameBoy.Picture -> Evergreen.V59.GameBoy.Picture
migrate_GameBoy_Picture old =
    { drawn = old.drawn
    , image = old.image
    }


migrate_GameBoy_SoundChunk : Evergreen.V58.GameBoy.SoundChunk -> Evergreen.V59.GameBoy.SoundChunk
migrate_GameBoy_SoundChunk old =
    { startAt = old.startAt
    , source = migrate_Audio_Source old.source
    }


migrate_NonemptyArray_NonemptyArray :
    (old_a -> new_a)
    -> Evergreen.V52.NonemptyArray.NonemptyArray old_a
    -> Evergreen.V52.NonemptyArray.NonemptyArray new_a
migrate_NonemptyArray_NonemptyArray migrate_a old =
    case old of
        Evergreen.V52.NonemptyArray.NonemptyArray w3_x0 w3_x1 ->
            Evergreen.V52.NonemptyArray.NonemptyArray (migrate_a w3_x0) (Array.map migrate_a w3_x1)


migrate_Ui_ElementCompact : Evergreen.V58.Ui.ElementCompact -> Evergreen.V59.Ui.ElementCompact
migrate_Ui_ElementCompact old =
    case old of
        Evergreen.V58.Ui.CompactTextInput w3_x0 ->
            Evergreen.V59.Ui.CompactTextInput
                ((\w3_r1 ->
                    { state = migrate_TextInput_Model w3_r1.state
                    , style = migrate_TextInput_Style w3_r1.style
                    , isValid = w3_r1.isValid
                    }
                 )
                    w3_x0
                )

        Evergreen.V58.Ui.CompactTextInputMultiline w3_x0 ->
            Evergreen.V59.Ui.CompactTextInputMultiline
                ((\w3_r1 ->
                    { state = migrate_TextInputMultiline_Model w3_r1.state
                    , style = migrate_TextInputMultiline_Style w3_r1.style
                    }
                 )
                    w3_x0
                )

        Evergreen.V58.Ui.CompactCodeEditor w3_x0 ->
            Evergreen.V59.Ui.CompactCodeEditor
                ((\w3_r1 ->
                    { state = migrate_CodeEditor_Model w3_r1.state
                    , style = migrate_CodeEditor_Style w3_r1.style
                    , underlines = migrate_CodeEditor_Underlines w3_r1.underlines
                    }
                 )
                    w3_x0
                )

        Evergreen.V58.Ui.CompactText w3_x0 ->
            Evergreen.V59.Ui.CompactText
                ((\w3_r1 ->
                    { fontSize = migrate_Sprite_FontSize w3_r1.fontSize
                    , segments = List.map migrate_Sprite_Segment w3_r1.segments
                    , cachedSize = migrate_Coord_Coord w3_r1.cachedSize
                    }
                 )
                    w3_x0
                )

        Evergreen.V58.Ui.CompactButton w3_x0 w3_x1 ->
            Evergreen.V59.Ui.CompactButton
                ((\w3_r1 ->
                    { state = migrate_Button_Model w3_r1.state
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

        Evergreen.V58.Ui.CompactRow w3_x0 w3_x1 ->
            Evergreen.V59.Ui.CompactRow (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V58.Ui.CompactColumn w3_x0 w3_x1 ->
            Evergreen.V59.Ui.CompactColumn (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V58.Ui.CompactSingle w3_x0 w3_x1 ->
            Evergreen.V59.Ui.CompactSingle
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

        Evergreen.V58.Ui.CompactInFront w3_x0 w3_x1 ->
            Evergreen.V59.Ui.CompactInFront
                ((\w3_r1 -> { cachedSize = migrate_Coord_Coord w3_r1.cachedSize }) w3_x0)
                (List.map (\( w3_t2_0, w3_t2_1 ) -> ( migrate_Coord_Coord w3_t2_0, migrate_Ui_NodeId w3_t2_1 )) w3_x1)

        Evergreen.V58.Ui.CompactQuads w3_x0 ->
            Evergreen.V59.Ui.CompactQuads
                ((\w3_r1 ->
                    { size = migrate_Coord_Coord w3_r1.size
                    , triangles = List.map migrate_Sprite_Triangle w3_r1.triangles
                    }
                 )
                    w3_x0
                )

        Evergreen.V58.Ui.CompactPicture w3_x0 ->
            Evergreen.V59.Ui.CompactPicture
                ((\w3_r1 ->
                    { size = migrate_Coord_Coord w3_r1.size
                    , scale = w3_r1.scale
                    , image = w3_r1.image
                    , sampling = migrate_Sprite_Sampling w3_r1.sampling
                    }
                 )
                    w3_x0
                )

        Evergreen.V58.Ui.CompactEmpty ->
            Evergreen.V59.Ui.CompactEmpty

        Evergreen.V58.Ui.CompactViewport w3_x0 w3_x1 ->
            Evergreen.V59.Ui.CompactViewport
                ((\w3_r1 ->
                    { state = migrate_Ui_ViewportModel w3_r1.state
                    , viewportHeight = Quantity.unsafe (Quantity.unwrap w3_r1.viewportHeight)
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)


migrate_Ui_Frame : Evergreen.V58.Ui.Frame -> Evergreen.V59.Ui.Frame
migrate_Ui_Frame old =
    { time = old.time
    , uiScale = old.uiScale
    , root = migrate_Ui_NodeId old.root
    }


migrate_AudioFile_AudioFile : Evergreen.V56.AudioFile.AudioFile -> Evergreen.V59.AudioFile.AudioFile
migrate_AudioFile_AudioFile old =
    case old of
        Evergreen.V56.AudioFile.AudioFile w3_x0 ->
            Evergreen.V59.AudioFile.AudioFile
                ((\w3_r1 -> { id = w3_r1.id, bytes = w3_r1.bytes, format = migrate_AudioFile_Format w3_r1.format })
                    w3_x0
                )


migrate_PictureZoom_Leaving : Evergreen.V58.PictureZoom.Leaving -> Evergreen.V59.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V58.PictureZoom.Placement -> Evergreen.V59.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V58.PictureZoom.State -> Evergreen.V59.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V58.PictureZoom.Fetching w3_x0 ->
            Evergreen.V59.PictureZoom.Fetching w3_x0

        Evergreen.V58.PictureZoom.Decoding w3_x0 ->
            Evergreen.V59.PictureZoom.Decoding w3_x0

        Evergreen.V58.PictureZoom.Shown w3_x0 ->
            Evergreen.V59.PictureZoom.Shown w3_x0

        Evergreen.V58.PictureZoom.Failed ->
            Evergreen.V59.PictureZoom.Failed


migrate_WebViewer_PageImage : Evergreen.V57.WebViewer.PageImage -> Evergreen.V59.WebViewer.PageImage
migrate_WebViewer_PageImage old =
    { url = old.url
    , alt = old.alt
    , state = migrate_WebViewer_ImageState old.state
    }


migrate_WebViewer_Sound : Evergreen.V57.WebViewer.Sound -> Evergreen.V59.WebViewer.Sound
migrate_WebViewer_Sound old =
    { url = old.url
    , file = migrate_AudioFile_AudioFile old.file
    , position = Quantity.unsafe (Quantity.unwrap old.position)
    , playingSince = old.playingSince
    }


migrate_Wikipedia_Address : Evergreen.V57.Wikipedia.Address -> Evergreen.V59.Wikipedia.Address
migrate_Wikipedia_Address old =
    case old of
        Evergreen.V57.Wikipedia.Home ->
            Evergreen.V59.Wikipedia.Home

        Evergreen.V57.Wikipedia.SearchFor w3_x0 ->
            Evergreen.V59.Wikipedia.SearchFor w3_x0

        Evergreen.V57.Wikipedia.ArticleAt w3_x0 ->
            Evergreen.V59.Wikipedia.ArticleAt w3_x0

        Evergreen.V57.Wikipedia.RandomArticle ->
            Evergreen.V59.Wikipedia.RandomArticle


migrate_Wikipedia_PageState : Evergreen.V57.Wikipedia.PageState -> Evergreen.V59.Wikipedia.PageState
migrate_Wikipedia_PageState old =
    case old of
        Evergreen.V57.Wikipedia.Loading ->
            Evergreen.V59.Wikipedia.Loading

        Evergreen.V57.Wikipedia.Results w3_x0 ->
            Evergreen.V59.Wikipedia.Results w3_x0

        Evergreen.V57.Wikipedia.Article w3_x0 ->
            Evergreen.V59.Wikipedia.Article
                ((\w3_r1 ->
                    { title = w3_r1.title
                    , blocks = w3_r1.blocks
                    , images = Array.map migrate_WebViewer_PageImage w3_r1.images
                    }
                 )
                    w3_x0
                )

        Evergreen.V57.Wikipedia.Failed w3_x0 ->
            Evergreen.V59.Wikipedia.Failed w3_x0

        Evergreen.V57.Wikipedia.Forgotten ->
            Evergreen.V59.Wikipedia.Forgotten


migrate_AsciiCollab_LocalGrid_LocalGrid :
    Evergreen.V58.AsciiCollab.LocalGrid.LocalGrid
    -> Evergreen.V59.AsciiCollab.LocalGrid.LocalGrid
migrate_AsciiCollab_LocalGrid_LocalGrid old =
    { grid = migrate_AsciiCollab_Types_Grid old.grid
    , undoHistory = old.undoHistory
    , redoHistory = old.redoHistory
    , user = migrate_AsciiCollab_Types_UserId old.user
    , hiddenUsers = SeqSet.fromList (List.map migrate_AsciiCollab_Types_UserId (SeqSet.toList old.hiddenUsers))
    , adminHiddenUsers =
        SeqSet.fromList
            (List.map migrate_AsciiCollab_Types_UserId (SeqSet.toList old.adminHiddenUsers))
    , viewBounds = migrate_AsciiCollab_Types_Bounds old.viewBounds
    , undoCurrent = old.undoCurrent
    }


migrate_AsciiCollab_Types_Change : Evergreen.V58.AsciiCollab.Types.Change -> Evergreen.V59.AsciiCollab.Types.Change
migrate_AsciiCollab_Types_Change old =
    case old of
        Evergreen.V58.AsciiCollab.Types.LocalChange w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.LocalChange (migrate_AsciiCollab_Types_LocalChange w3_x0)

        Evergreen.V58.AsciiCollab.Types.ServerChange w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.ServerChange (migrate_AsciiCollab_Types_ServerChange w3_x0)

        Evergreen.V58.AsciiCollab.Types.ClientChange w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.ClientChange (migrate_AsciiCollab_Types_ClientChange w3_x0)


migrate_AsciiCollab_Types_Ascii : Evergreen.V58.AsciiCollab.Types.Ascii -> Evergreen.V59.AsciiCollab.Types.Ascii
migrate_AsciiCollab_Types_Ascii old =
    case old of
        Evergreen.V58.AsciiCollab.Types.Ascii w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.Ascii w3_x0


migrate_AsciiCollab_Types_Nonempty :
    (old_a -> new_a)
    -> Evergreen.V58.AsciiCollab.Types.Nonempty old_a
    -> Evergreen.V59.AsciiCollab.Types.Nonempty new_a
migrate_AsciiCollab_Types_Nonempty migrate_a old =
    case old of
        Evergreen.V58.AsciiCollab.Types.Nonempty w3_x0 w3_x1 ->
            Evergreen.V59.AsciiCollab.Types.Nonempty (migrate_a w3_x0) (List.map migrate_a w3_x1)


migrate_Blogs_Content : Evergreen.V57.Blogs.Content -> Evergreen.V59.Blogs.Content
migrate_Blogs_Content old =
    { blocks = old.blocks
    , images = Array.map migrate_WebViewer_PageImage old.images
    }


migrate_Code_Types_GitWork : Evergreen.V58.Code.Types.GitWork -> Evergreen.V59.Code.Types.GitWork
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


migrate_Audio_Source : Evergreen.V56.Audio.Source -> Evergreen.V59.Audio.Source
migrate_Audio_Source old =
    case old of
        Evergreen.V56.Audio.Source w3_x0 ->
            Evergreen.V59.Audio.Source (migrate_Audio_SourceContents w3_x0)


migrate_Button_Model : Evergreen.V57.Button.Model -> Evergreen.V59.Button.Model
migrate_Button_Model old =
    { buttonDown = Maybe.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Coord_Coord w3_t2_1 )) old.buttonDown
    }


migrate_CodeEditor_Model : Evergreen.V58.CodeEditor.Model -> Evergreen.V59.CodeEditor.Model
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


migrate_CodeEditor_Style : Evergreen.V58.CodeEditor.Style -> Evergreen.V59.CodeEditor.Style
migrate_CodeEditor_Style old =
    { fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_CodeEditor_Underlines : Evergreen.V58.CodeEditor.Underlines -> Evergreen.V59.CodeEditor.Underlines
migrate_CodeEditor_Underlines old =
    { revision = old.revision
    , regions = old.regions
    }


migrate_Sprite_FontSize : Evergreen.V58.Sprite.FontSize -> Evergreen.V59.Sprite.FontSize
migrate_Sprite_FontSize old =
    case old of
        Evergreen.V58.Sprite.Small ->
            Evergreen.V59.Sprite.Small

        Evergreen.V58.Sprite.Big ->
            Evergreen.V59.Sprite.Big


migrate_Sprite_Sampling : Evergreen.V58.Sprite.Sampling -> Evergreen.V59.Sprite.Sampling
migrate_Sprite_Sampling old =
    case old of
        Evergreen.V58.Sprite.Nearest ->
            Evergreen.V59.Sprite.Nearest

        Evergreen.V58.Sprite.Linear ->
            Evergreen.V59.Sprite.Linear


migrate_Sprite_Segment : Evergreen.V58.Sprite.Segment -> Evergreen.V59.Sprite.Segment
migrate_Sprite_Segment old =
    { text = old.text
    , color = old.color
    , font = migrate_Sprite_Font old.font
    , decorations = List.map migrate_Sprite_Decoration old.decorations
    , link = old.link
    }


migrate_Sprite_Triangle : Evergreen.V58.Sprite.Triangle old_units -> Evergreen.V59.Sprite.Triangle new_units
migrate_Sprite_Triangle old =
    case old of
        Evergreen.V58.Sprite.Triangle w3_x0 ->
            Evergreen.V59.Sprite.Triangle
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


migrate_TextInput_Model : Evergreen.V58.TextInput.Model -> Evergreen.V59.TextInput.Model
migrate_TextInput_Model old =
    { current = migrate_TextInput_State old.current
    , undoHistory = List.map migrate_TextInput_State old.undoHistory
    , redoHistory = List.map migrate_TextInput_State old.redoHistory
    , lastClick = Maybe.map migrate_TextInput_Click old.lastClick
    }


migrate_TextInput_Style : Evergreen.V58.TextInput.Style -> Evergreen.V59.TextInput.Style
migrate_TextInput_Style old =
    { font = migrate_Sprite_Font old.font
    , fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , masked = old.masked
    }


migrate_TextInputMultiline_Model : Evergreen.V58.TextInputMultiline.Model -> Evergreen.V59.TextInputMultiline.Model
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


migrate_TextInputMultiline_Style : Evergreen.V58.TextInputMultiline.Style -> Evergreen.V59.TextInputMultiline.Style
migrate_TextInputMultiline_Style old =
    { font = migrate_Sprite_Font old.font
    , fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_Ui_NodeId : Evergreen.V58.Ui.NodeId -> Evergreen.V59.Ui.NodeId
migrate_Ui_NodeId old =
    old


migrate_Ui_Padding : Evergreen.V58.Ui.Padding -> Evergreen.V59.Ui.Padding
migrate_Ui_Padding old =
    { top = old.top
    , bottom = old.bottom
    , left = old.left
    , right = old.right
    }


migrate_Ui_RowColumn : Evergreen.V58.Ui.RowColumn -> Evergreen.V59.Ui.RowColumn
migrate_Ui_RowColumn old =
    { gap = old.gap
    , cachedSize = migrate_Coord_Coord old.cachedSize
    }


migrate_Ui_Style : Evergreen.V58.Ui.Style -> Evergreen.V59.Ui.Style
migrate_Ui_Style old =
    case old of
        Evergreen.V58.Ui.NoBorderOrFill ->
            Evergreen.V59.Ui.NoBorderOrFill

        Evergreen.V58.Ui.BorderOnly w3_x0 ->
            Evergreen.V59.Ui.BorderOnly w3_x0

        Evergreen.V58.Ui.FillOnly w3_x0 ->
            Evergreen.V59.Ui.FillOnly w3_x0

        Evergreen.V58.Ui.BorderAndFill w3_x0 ->
            Evergreen.V59.Ui.BorderAndFill w3_x0

        Evergreen.V58.Ui.BorderFillAndDots w3_x0 ->
            Evergreen.V59.Ui.BorderFillAndDots w3_x0


migrate_Ui_ViewportModel : Evergreen.V58.Ui.ViewportModel -> Evergreen.V59.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_AudioFile_Format : Evergreen.V56.AudioFile.Format -> Evergreen.V59.AudioFile.Format
migrate_AudioFile_Format old =
    case old of
        Evergreen.V56.AudioFile.Mp3Format w3_x0 ->
            Evergreen.V59.AudioFile.Mp3Format w3_x0


migrate_WebViewer_ImageState : Evergreen.V57.WebViewer.ImageState -> Evergreen.V59.WebViewer.ImageState
migrate_WebViewer_ImageState old =
    case old of
        Evergreen.V57.WebViewer.ImageLoading ->
            Evergreen.V59.WebViewer.ImageLoading

        Evergreen.V57.WebViewer.ImageLoaded w3_x0 ->
            Evergreen.V59.WebViewer.ImageLoaded (LargeData.migrate w3_x0)

        Evergreen.V57.WebViewer.ImageFailed w3_x0 ->
            Evergreen.V59.WebViewer.ImageFailed w3_x0


migrate_AsciiCollab_Types_Bounds :
    Evergreen.V58.AsciiCollab.Types.Bounds old_unit
    -> Evergreen.V59.AsciiCollab.Types.Bounds new_unit
migrate_AsciiCollab_Types_Bounds old =
    case old of
        Evergreen.V58.AsciiCollab.Types.Bounds w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.Bounds
                ((\w3_r1 -> { min = migrate_Coord_Coord w3_r1.min, max = migrate_Coord_Coord w3_r1.max }) w3_x0)


migrate_AsciiCollab_Types_Grid : Evergreen.V58.AsciiCollab.Types.Grid -> Evergreen.V59.AsciiCollab.Types.Grid
migrate_AsciiCollab_Types_Grid old =
    case old of
        Evergreen.V58.AsciiCollab.Types.Grid w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.Grid (Dict.map (\_ -> migrate_AsciiCollab_Types_Cell) w3_x0)


migrate_AsciiCollab_Types_ClientChange :
    Evergreen.V58.AsciiCollab.Types.ClientChange
    -> Evergreen.V59.AsciiCollab.Types.ClientChange
migrate_AsciiCollab_Types_ClientChange old =
    case old of
        Evergreen.V58.AsciiCollab.Types.ViewBoundsChange w3_x0 w3_x1 ->
            Evergreen.V59.AsciiCollab.Types.ViewBoundsChange
                (migrate_AsciiCollab_Types_Bounds w3_x0)
                (List.map
                    (\( w3_t2_0, w3_t2_1 ) -> ( migrate_Coord_Coord w3_t2_0, migrate_AsciiCollab_Types_Cell w3_t2_1 ))
                    w3_x1
                )


migrate_AsciiCollab_Types_ServerChange :
    Evergreen.V58.AsciiCollab.Types.ServerChange
    -> Evergreen.V59.AsciiCollab.Types.ServerChange
migrate_AsciiCollab_Types_ServerChange old =
    case old of
        Evergreen.V58.AsciiCollab.Types.ServerGridChange w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.ServerGridChange (migrate_AsciiCollab_Types_GridChangeData w3_x0)

        Evergreen.V58.AsciiCollab.Types.ServerUndoPoint w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.ServerUndoPoint
                ((\w3_r1 -> { userId = migrate_AsciiCollab_Types_UserId w3_r1.userId, undoPoints = w3_r1.undoPoints })
                    w3_x0
                )

        Evergreen.V58.AsciiCollab.Types.ServerToggleUserVisibilityForAll w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.ServerToggleUserVisibilityForAll (migrate_AsciiCollab_Types_UserId w3_x0)


migrate_Code_Types_GitStep : Evergreen.V58.Code.Types.GitStep -> Evergreen.V59.Code.Types.GitStep
migrate_Code_Types_GitStep old =
    case old of
        Evergreen.V58.Code.Types.GettingBase ->
            Evergreen.V59.Code.Types.GettingBase

        Evergreen.V58.Code.Types.SendingFile w3_x0 ->
            Evergreen.V59.Code.Types.SendingFile w3_x0

        Evergreen.V58.Code.Types.MakingTree ->
            Evergreen.V59.Code.Types.MakingTree

        Evergreen.V58.Code.Types.MakingCommit ->
            Evergreen.V59.Code.Types.MakingCommit

        Evergreen.V58.Code.Types.Pushing w3_x0 ->
            Evergreen.V59.Code.Types.Pushing w3_x0

        Evergreen.V58.Code.Types.MakingBranch w3_x0 w3_x1 ->
            Evergreen.V59.Code.Types.MakingBranch w3_x0 w3_x1


migrate_Audio_SourceContents : Evergreen.V56.Audio.SourceContents -> Evergreen.V59.Audio.SourceContents
migrate_Audio_SourceContents old =
    case old of
        Evergreen.V56.Audio.Samples w3_x0 ->
            Evergreen.V59.Audio.Samples (migrate_Audio_SourceData w3_x0)

        Evergreen.V56.Audio.File w3_x0 ->
            Evergreen.V59.Audio.File (migrate_AudioFile_AudioFile w3_x0)


migrate_CodeEditor_Changes : Evergreen.V58.CodeEditor.Changes -> Evergreen.V59.CodeEditor.Changes
migrate_CodeEditor_Changes old =
    { revision = old.revision
    , key = old.key
    , ranges = old.ranges
    }


migrate_CodeEditor_Step : Evergreen.V58.CodeEditor.Step -> Evergreen.V59.CodeEditor.Step
migrate_CodeEditor_Step old =
    { changes = List.map migrate_CodeEditor_Change old.changes
    , before = migrate_CodeEditor_Selection old.before
    , after = migrate_CodeEditor_Selection old.after
    , revisionBefore = old.revisionBefore
    , revisionAfter = old.revisionAfter
    , time = old.time
    }


migrate_CodeEditor_Document_Document :
    Evergreen.V56.CodeEditor.Document.Document
    -> Evergreen.V59.CodeEditor.Document.Document
migrate_CodeEditor_Document_Document old =
    { chunks = Array.map migrate_CodeEditor_Document_Chunk old.chunks
    , length = old.length
    , lineCount = old.lineCount
    , search = Evergreen.V59.CodeEditor.Document.noSearch

    {- search is new in version 59 -}
    , columns = old.columns
    , declarations = old.declarations
    }


migrate_TextInput_Click : Evergreen.V58.TextInput.Click -> Evergreen.V59.TextInput.Click
migrate_TextInput_Click old =
    { time = old.time
    , clicks = old.clicks
    , index = old.index
    }


migrate_Sprite_Decoration : Evergreen.V58.Sprite.Decoration -> Evergreen.V59.Sprite.Decoration
migrate_Sprite_Decoration old =
    case old of
        Evergreen.V58.Sprite.Underline ->
            Evergreen.V59.Sprite.Underline

        Evergreen.V58.Sprite.Strikethrough ->
            Evergreen.V59.Sprite.Strikethrough


migrate_Sprite_Font : Evergreen.V58.Sprite.Font -> Evergreen.V59.Sprite.Font
migrate_Sprite_Font old =
    case old of
        Evergreen.V58.Sprite.Sans w3_x0 ->
            Evergreen.V59.Sprite.Sans (migrate_Sprite_Style w3_x0)

        Evergreen.V58.Sprite.Mono ->
            Evergreen.V59.Sprite.Mono


migrate_Sprite_Tile : Evergreen.V58.Sprite.Tile -> Evergreen.V59.Sprite.Tile
migrate_Sprite_Tile old =
    { left = old.left
    , top = old.top
    , width = old.width
    , height = old.height
    }


migrate_Sprite_UvSpace : Evergreen.V58.Sprite.UvSpace -> Evergreen.V59.Sprite.UvSpace
migrate_Sprite_UvSpace old =
    case old of
        Evergreen.V58.Sprite.AtlasPixels ->
            Evergreen.V59.Sprite.AtlasPixels

        Evergreen.V58.Sprite.InSprite w3_x0 ->
            Evergreen.V59.Sprite.InSprite w3_x0

        Evergreen.V58.Sprite.InImage ->
            Evergreen.V59.Sprite.InImage

        Evergreen.V58.Sprite.InChunk w3_x0 ->
            Evergreen.V59.Sprite.InChunk w3_x0

        Evergreen.V58.Sprite.InEmoji w3_x0 ->
            Evergreen.V59.Sprite.InEmoji w3_x0


migrate_Sprite_Vertex : Evergreen.V58.Sprite.Vertex -> Evergreen.V59.Sprite.Vertex
migrate_Sprite_Vertex old =
    { x = old.x
    , y = old.y
    , u = old.u
    , v = old.v
    }


migrate_TextInput_State : Evergreen.V58.TextInput.State -> Evergreen.V59.TextInput.State
migrate_TextInput_State old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    , text = old.text
    }


migrate_WebViewer_Picture : Evergreen.V57.WebViewer.Picture -> Evergreen.V59.WebViewer.Picture
migrate_WebViewer_Picture old =
    old


migrate_AsciiCollab_Types_Cell : Evergreen.V58.AsciiCollab.Types.Cell -> Evergreen.V59.AsciiCollab.Types.Cell
migrate_AsciiCollab_Types_Cell old =
    case old of
        Evergreen.V58.AsciiCollab.Types.Cell w3_x0 ->
            Evergreen.V59.AsciiCollab.Types.Cell
                ((\w3_r1 ->
                    { history =
                        List.map
                            (\w3_r3 ->
                                { userId = migrate_AsciiCollab_Types_UserId w3_r3.userId
                                , position = w3_r3.position
                                , line = migrate_AsciiCollab_Types_Nonempty migrate_AsciiCollab_Types_Ascii w3_r3.line
                                }
                            )
                            w3_r1.history
                    , undoPoint = w3_r1.undoPoint
                    }
                 )
                    w3_x0
                )


migrate_AsciiCollab_Types_GridChangeData :
    Evergreen.V58.AsciiCollab.Types.GridChangeData
    -> Evergreen.V59.AsciiCollab.Types.GridChangeData
migrate_AsciiCollab_Types_GridChangeData old =
    { cellPosition = migrate_Coord_Coord old.cellPosition
    , localPosition = old.localPosition
    , change = migrate_AsciiCollab_Types_Nonempty migrate_AsciiCollab_Types_Ascii old.change
    , userId = migrate_AsciiCollab_Types_UserId old.userId
    }


migrate_Audio_SourceData : Evergreen.V56.Audio.SourceData -> Evergreen.V59.Audio.SourceData
migrate_Audio_SourceData old =
    { id = old.id
    , sampleRate = old.sampleRate
    , channels = old.channels
    , samples = old.samples
    }


migrate_CodeEditor_Change : Evergreen.V58.CodeEditor.Change -> Evergreen.V59.CodeEditor.Change
migrate_CodeEditor_Change old =
    { at = old.at
    , removed = old.removed
    , inserted = old.inserted
    }


migrate_CodeEditor_Selection : Evergreen.V58.CodeEditor.Selection -> Evergreen.V59.CodeEditor.Selection
migrate_CodeEditor_Selection old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    }


migrate_CodeEditor_Document_Chunk : Evergreen.V56.CodeEditor.Document.Chunk -> Evergreen.V59.CodeEditor.Document.Chunk
migrate_CodeEditor_Document_Chunk old =
    { lines = Array.map migrate_CodeEditor_Document_Line old.lines
    , chars = old.chars
    , rows = old.rows
    , rowsColumns = old.rowsColumns
    , matches = old.matches
    }


migrate_Sprite_Style : Evergreen.V58.Sprite.Style -> Evergreen.V59.Sprite.Style
migrate_Sprite_Style old =
    case old of
        Evergreen.V58.Sprite.Regular ->
            Evergreen.V59.Sprite.Regular

        Evergreen.V58.Sprite.Bold ->
            Evergreen.V59.Sprite.Bold

        Evergreen.V58.Sprite.Italic ->
            Evergreen.V59.Sprite.Italic

        Evergreen.V58.Sprite.BoldItalic ->
            Evergreen.V59.Sprite.BoldItalic


migrate_CodeEditor_Document_Line : Evergreen.V56.CodeEditor.Document.Line -> Evergreen.V59.CodeEditor.Document.Line
migrate_CodeEditor_Document_Line old =
    { text = old.text
    , length = old.length
    , start = old.start
    , matches = old.matches
    }
