module Generated.ModelTree exposing (model)

{-| WRITTEN BY tools/wire: DON'T EDIT IT. `make` writes it again from the Model's types.

The Model as a tree, for the Model viewer app (see elm/src/ModelTree.elm): a
`ModelTree.Tree` for each type the Model is made of. An opaque type shows as its name,
unless its module exposes a `modelTree<Type>` that says how to show it.

-}

import ActiveTime
import AsciiCollab
import AsciiCollab.Types
import AtChat
import AtChat.Call
import AtChat.Discord
import AtChat.Embed
import AtChat.Encryption
import AtChat.FileName
import AtChat.FileStatus
import AtChat.Id
import AtChat.RichText
import AtChat.SafeFloat
import AtChat.Slack
import AtChat.TimeInMinutes
import AtChat.Types
import AtChat.UInt64
import AtChat.Url
import AuditLog
import Blogs
import Blogs.Types
import Bluesky.Api
import Bluesky.Types
import BootInfo
import Calculator
import Calculator.Types
import Calendar.ICal
import Calendar.Types
import Calendar.Zone
import Chess.Bot
import Chess.Rules
import Chess.Sounds
import Chess.Types
import Code.Types
import Code.Undo
import Display
import Doom
import Doom.Types
import Editor.Types
import Effect
import ElmSyntax
import Email
import Email.Types
import FilePicker.Types
import GameBoy
import GameBoy.Types
import Git.Types
import GoGame.Bot
import GoGame.Rules
import GoGame.Types
import HackerNews
import HackerNews.Types
import Install
import Install.Types
import Layout
import MediaViewer
import MediaViewer.Types
import MidiViewer.Midi
import MidiViewer.Types
import ModelTree
import ModelViewer.Types
import Music.Types
import Network
import Network.Types
import News.Types
import Nonempty
import NonemptyString
import OneOrGreater
import Paint.Types
import PictureInfo
import PictureZoom
import Reddit.Api
import Reddit.Types
import Replay.Types
import Rules.Config
import Rules.Halts.SizeChange
import SavedPictures
import Spreadsheet.Types
import Sprite
import Sprites
import StartupSound
import Syncthing
import Syncthing.Protocol
import Syncthing.Types
import SystemInfo.Types
import TicTacToe
import TicTacToe.Types
import TypeCheck.Saved
import Ui
import UiId
import VectorEditor.Shape
import VectorEditor.Types
import Weather
import Weather.Types
import WebViewer
import WebViewer.Types
import Wikipedia
import Wikipedia.Types
import Workers
import WorldMap
import WorldMap.Types
import YouTube
import YouTube.Api
import YouTube.Types


model put value =
    tree_Main_Model put value


tree_About_Types_SystemInfo put value =
    ModelTree.record [ "kernel", "cpu", "commit", "build", "restarts" ] (field_About_Types_SystemInfo put value)


field_About_Types_SystemInfo put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | kernel = x })) value.kernel

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | cpu = x })) value.cpu

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | commit = x })) value.commit

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | build = x })) value.build

        _ ->
            ModelTree.list (\put1 value1 -> ModelTree.fields [ ( "at", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | at = x1 })) value1.at ), ( "why", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | why = x1 })) value1.why ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | restarts = x })) value.restarts


tree_ActiveTime_Day put value =
    case value of
        ActiveTime.Day _ ->
            ModelTree.variant "Day" 1 (args_ActiveTime_Day put value) [] (ModelTree.unchanged put value)


args_ActiveTime_Day put value i =
    case value of
        ActiveTime.Day a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (ActiveTime.Day new))) a0


tree_AsciiCollab_Connection put value =
    case value of
        AsciiCollab.Disconnected _ ->
            ModelTree.variant "Disconnected" 1 (args_AsciiCollab_Connection put value) names_AsciiCollab_Connection (choose_AsciiCollab_Connection put)

        AsciiCollab.WaitingForId ->
            ModelTree.variant "WaitingForId" 0 (args_AsciiCollab_Connection put value) names_AsciiCollab_Connection (choose_AsciiCollab_Connection put)

        AsciiCollab.Connecting ->
            ModelTree.variant "Connecting" 0 (args_AsciiCollab_Connection put value) names_AsciiCollab_Connection (choose_AsciiCollab_Connection put)

        AsciiCollab.Connected ->
            ModelTree.variant "Connected" 0 (args_AsciiCollab_Connection put value) names_AsciiCollab_Connection (choose_AsciiCollab_Connection put)

        AsciiCollab.Outdated _ ->
            ModelTree.variant "Outdated" 1 (args_AsciiCollab_Connection put value) names_AsciiCollab_Connection (choose_AsciiCollab_Connection put)


args_AsciiCollab_Connection put value i =
    case value of
        AsciiCollab.Disconnected a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "reason", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | reason = x1 })) value1.reason ), ( "retryAt", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | retryAt = x1 })) value1.retryAt ) ]) (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Disconnected new))) a0

        AsciiCollab.WaitingForId ->
            ModelTree.noChild i

        AsciiCollab.Connecting ->
            ModelTree.noChild i

        AsciiCollab.Connected ->
            ModelTree.noChild i

        AsciiCollab.Outdated a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Outdated new))) a0


names_AsciiCollab_Connection =
    [ "WaitingForId"
    , "Connecting"
    , "Connected"
    ]


choose_AsciiCollab_Connection put i =
    case i of
        0 ->
            ModelTree.apply put AsciiCollab.WaitingForId

        1 ->
            ModelTree.apply put AsciiCollab.Connecting

        _ ->
            ModelTree.apply put AsciiCollab.Connected


tree_AsciiCollab_Hovered put value =
    case value of
        AsciiCollab.HoveringNothing ->
            ModelTree.variant "HoveringNothing" 0 (args_AsciiCollab_Hovered put value) names_AsciiCollab_Hovered (choose_AsciiCollab_Hovered put)

        AsciiCollab.HoveringGrid _ ->
            ModelTree.variant "HoveringGrid" 1 (args_AsciiCollab_Hovered put value) names_AsciiCollab_Hovered (choose_AsciiCollab_Hovered put)

        AsciiCollab.HoveringUser _ ->
            ModelTree.variant "HoveringUser" 1 (args_AsciiCollab_Hovered put value) names_AsciiCollab_Hovered (choose_AsciiCollab_Hovered put)


args_AsciiCollab_Hovered put value i =
    case value of
        AsciiCollab.HoveringNothing ->
            ModelTree.noChild i

        AsciiCollab.HoveringGrid a0 ->
            tree_Coord_Coord (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.HoveringGrid new))) a0

        AsciiCollab.HoveringUser a0 ->
            tree_AsciiCollab_Types_UserId (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.HoveringUser new))) a0


names_AsciiCollab_Hovered =
    [ "HoveringNothing"
    ]


choose_AsciiCollab_Hovered put _ =
    ModelTree.apply put AsciiCollab.HoveringNothing


tree_AsciiCollab_Model put value =
    ModelTree.record [ "connection", "clientId", "sessionCookie", "nextSeq", "unacked", "state", "cursor", "viewPoint", "zoom", "tool", "leftButton", "middleButton", "lastLeftUp", "hovered", "contextMenu", "highlightedAt", "notifyMe", "pendingChanges", "now", "lastUndoPoint", "lastSent" ] (field_AsciiCollab_Model put value)


field_AsciiCollab_Model put value i =
    case i of
        0 ->
            tree_AsciiCollab_Connection (ModelTree.Put (\x -> ModelTree.apply put { value | connection = x })) value.connection

        1 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | clientId = x })) value.clientId

        2 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | sessionCookie = x })) value.sessionCookie

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | nextSeq = x })) value.nextSeq

        4 ->
            ModelTree.list (\put1 value1 -> ModelTree.fields [ ( "seq", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | seq = x1 })) value1.seq ), ( "data", \() -> ModelTree.bytes (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | data = x1 })) value1.data ), ( "sentAt", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | sentAt = x1 })) value1.sentAt ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | unacked = x })) value.unacked

        5 ->
            tree_AsciiCollab_State (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state

        6 ->
            tree_AsciiCollab_TextCursor (ModelTree.Put (\x -> ModelTree.apply put { value | cursor = x })) value.cursor

        7 ->
            (\put1 value1 -> ModelTree.fields [ ( "x", \() -> ModelTree.float (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | x = x1 })) value1.x ), ( "y", \() -> ModelTree.float (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | y = x1 })) value1.y ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | viewPoint = x })) value.viewPoint

        8 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | zoom = x })) value.zoom

        9 ->
            tree_AsciiCollab_Types_Tool (ModelTree.Put (\x -> ModelTree.apply put { value | tool = x })) value.tool

        10 ->
            ModelTree.maybe tree_AsciiCollab_Press (ModelTree.Put (\x -> ModelTree.apply put { value | leftButton = x })) value.leftButton

        11 ->
            ModelTree.maybe tree_AsciiCollab_Press (ModelTree.Put (\x -> ModelTree.apply put { value | middleButton = x })) value.middleButton

        12 ->
            ModelTree.maybe (\put1 value1 -> ModelTree.fields [ ( "at", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | at = x1 })) value1.at ), ( "position", \() -> tree_Coord_Coord (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | position = x1 })) value1.position ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | lastLeftUp = x })) value.lastLeftUp

        13 ->
            tree_AsciiCollab_Hovered (ModelTree.Put (\x -> ModelTree.apply put { value | hovered = x })) value.hovered

        14 ->
            ModelTree.maybe (\put1 value1 -> ModelTree.fields [ ( "userId", \() -> tree_AsciiCollab_Types_UserId (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | userId = x1 })) value1.userId ), ( "at", \() -> tree_Coord_Coord (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | at = x1 })) value1.at ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | contextMenu = x })) value.contextMenu

        15 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | highlightedAt = x })) value.highlightedAt

        16 ->
            tree_AsciiCollab_NotifyMe (ModelTree.Put (\x -> ModelTree.apply put { value | notifyMe = x })) value.notifyMe

        17 ->
            ModelTree.list tree_AsciiCollab_Types_LocalChange (ModelTree.Put (\x -> ModelTree.apply put { value | pendingChanges = x })) value.pendingChanges

        18 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | now = x })) value.now

        19 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | lastUndoPoint = x })) value.lastUndoPoint

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | lastSent = x })) value.lastSent


tree_AsciiCollab_NotifyMe put value =
    case value of
        AsciiCollab.NotShown ->
            ModelTree.variant "NotShown" 0 (args_AsciiCollab_NotifyMe put value) names_AsciiCollab_NotifyMe (choose_AsciiCollab_NotifyMe put)

        AsciiCollab.Form _ ->
            ModelTree.variant "Form" 1 (args_AsciiCollab_NotifyMe put value) names_AsciiCollab_NotifyMe (choose_AsciiCollab_NotifyMe put)

        AsciiCollab.Confirmed ->
            ModelTree.variant "Confirmed" 0 (args_AsciiCollab_NotifyMe put value) names_AsciiCollab_NotifyMe (choose_AsciiCollab_NotifyMe put)

        AsciiCollab.SubmitFailed ->
            ModelTree.variant "SubmitFailed" 0 (args_AsciiCollab_NotifyMe put value) names_AsciiCollab_NotifyMe (choose_AsciiCollab_NotifyMe put)


args_AsciiCollab_NotifyMe put value i =
    case value of
        AsciiCollab.NotShown ->
            ModelTree.noChild i

        AsciiCollab.Form a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "status", \() -> tree_AsciiCollab_SubmitStatus (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | status = x1 })) value1.status ), ( "email", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | email = x1 })) value1.email ), ( "frequency", \() -> ModelTree.maybe tree_AsciiCollab_Types_Frequency (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | frequency = x1 })) value1.frequency ) ]) (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Form new))) a0

        AsciiCollab.Confirmed ->
            ModelTree.noChild i

        AsciiCollab.SubmitFailed ->
            ModelTree.noChild i


names_AsciiCollab_NotifyMe =
    [ "NotShown"
    , "Confirmed"
    , "SubmitFailed"
    ]


choose_AsciiCollab_NotifyMe put i =
    case i of
        0 ->
            ModelTree.apply put AsciiCollab.NotShown

        1 ->
            ModelTree.apply put AsciiCollab.Confirmed

        _ ->
            ModelTree.apply put AsciiCollab.SubmitFailed


tree_AsciiCollab_Press put value =
    ModelTree.record [ "start", "startCharacter", "current" ] (field_AsciiCollab_Press put value)


field_AsciiCollab_Press put value i =
    case i of
        0 ->
            tree_Coord_Coord (ModelTree.Put (\x -> ModelTree.apply put { value | start = x })) value.start

        1 ->
            tree_Coord_Coord (ModelTree.Put (\x -> ModelTree.apply put { value | startCharacter = x })) value.startCharacter

        _ ->
            tree_Coord_Coord (ModelTree.Put (\x -> ModelTree.apply put { value | current = x })) value.current


tree_AsciiCollab_State put value =
    case value of
        AsciiCollab.NotLoaded ->
            ModelTree.variant "NotLoaded" 0 (args_AsciiCollab_State put value) names_AsciiCollab_State (choose_AsciiCollab_State put)

        AsciiCollab.Loaded _ ->
            ModelTree.variant "Loaded" 1 (args_AsciiCollab_State put value) names_AsciiCollab_State (choose_AsciiCollab_State put)


args_AsciiCollab_State put value i =
    case value of
        AsciiCollab.NotLoaded ->
            ModelTree.noChild i

        AsciiCollab.Loaded a0 ->
            tree_AsciiCollab_LocalGrid_LocalModel (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Loaded new))) a0


names_AsciiCollab_State =
    [ "NotLoaded"
    ]


choose_AsciiCollab_State put _ =
    ModelTree.apply put AsciiCollab.NotLoaded


tree_AsciiCollab_SubmitStatus put value =
    case value of
        AsciiCollab.Editing ->
            ModelTree.variant "Editing" 0 ModelTree.noChild names_AsciiCollab_SubmitStatus (choose_AsciiCollab_SubmitStatus put)

        AsciiCollab.EditingWithError ->
            ModelTree.variant "EditingWithError" 0 ModelTree.noChild names_AsciiCollab_SubmitStatus (choose_AsciiCollab_SubmitStatus put)

        AsciiCollab.SendingToBackend ->
            ModelTree.variant "SendingToBackend" 0 ModelTree.noChild names_AsciiCollab_SubmitStatus (choose_AsciiCollab_SubmitStatus put)

        AsciiCollab.WaitingOnConfirmation ->
            ModelTree.variant "WaitingOnConfirmation" 0 ModelTree.noChild names_AsciiCollab_SubmitStatus (choose_AsciiCollab_SubmitStatus put)


names_AsciiCollab_SubmitStatus =
    [ "Editing"
    , "EditingWithError"
    , "SendingToBackend"
    , "WaitingOnConfirmation"
    ]


choose_AsciiCollab_SubmitStatus put i =
    case i of
        0 ->
            ModelTree.apply put AsciiCollab.Editing

        1 ->
            ModelTree.apply put AsciiCollab.EditingWithError

        2 ->
            ModelTree.apply put AsciiCollab.SendingToBackend

        _ ->
            ModelTree.apply put AsciiCollab.WaitingOnConfirmation


tree_AsciiCollab_TextCursor put value =
    ModelTree.record [ "position", "startingColumn", "size" ] (field_AsciiCollab_TextCursor put value)


field_AsciiCollab_TextCursor put value i =
    case i of
        0 ->
            tree_Coord_Coord (ModelTree.Put (\x -> ModelTree.apply put { value | position = x })) value.position

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | startingColumn = x })) value.startingColumn

        _ ->
            tree_Coord_Coord (ModelTree.Put (\x -> ModelTree.apply put { value | size = x })) value.size


tree_AsciiCollab_LocalGrid_LocalGrid put value =
    ModelTree.record [ "grid", "undoHistory", "redoHistory", "user", "hiddenUsers", "adminHiddenUsers", "viewBounds", "undoCurrent" ] (field_AsciiCollab_LocalGrid_LocalGrid put value)


field_AsciiCollab_LocalGrid_LocalGrid put value i =
    case i of
        0 ->
            tree_AsciiCollab_Types_Grid (ModelTree.Put (\x -> ModelTree.apply put { value | grid = x })) value.grid

        1 ->
            ModelTree.list (ModelTree.dict (ModelTree.tuple2 ModelTree.int ModelTree.int) ModelTree.int) (ModelTree.Put (\x -> ModelTree.apply put { value | undoHistory = x })) value.undoHistory

        2 ->
            ModelTree.list (ModelTree.dict (ModelTree.tuple2 ModelTree.int ModelTree.int) ModelTree.int) (ModelTree.Put (\x -> ModelTree.apply put { value | redoHistory = x })) value.redoHistory

        3 ->
            tree_AsciiCollab_Types_UserId (ModelTree.Put (\x -> ModelTree.apply put { value | user = x })) value.user

        4 ->
            ModelTree.seqSet tree_AsciiCollab_Types_UserId (ModelTree.Put (\x -> ModelTree.apply put { value | hiddenUsers = x })) value.hiddenUsers

        5 ->
            ModelTree.seqSet tree_AsciiCollab_Types_UserId (ModelTree.Put (\x -> ModelTree.apply put { value | adminHiddenUsers = x })) value.adminHiddenUsers

        6 ->
            tree_AsciiCollab_Types_Bounds (ModelTree.Put (\x -> ModelTree.apply put { value | viewBounds = x })) value.viewBounds

        _ ->
            ModelTree.dict (ModelTree.tuple2 ModelTree.int ModelTree.int) ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | undoCurrent = x })) value.undoCurrent


tree_AsciiCollab_LocalGrid_LocalModel put value =
    ModelTree.record [ "localMsgs", "localModel", "model" ] (field_AsciiCollab_LocalGrid_LocalModel put value)


field_AsciiCollab_LocalGrid_LocalModel put value i =
    case i of
        0 ->
            ModelTree.list tree_AsciiCollab_Types_Change (ModelTree.Put (\x -> ModelTree.apply put { value | localMsgs = x })) value.localMsgs

        1 ->
            tree_AsciiCollab_LocalGrid_LocalGrid (ModelTree.Put (\x -> ModelTree.apply put { value | localModel = x })) value.localModel

        _ ->
            tree_AsciiCollab_LocalGrid_LocalGrid (ModelTree.Put (\x -> ModelTree.apply put { value | model = x })) value.model


tree_AsciiCollab_Types_Ascii put value =
    case value of
        AsciiCollab.Types.Ascii _ ->
            ModelTree.variant "Ascii" 1 (args_AsciiCollab_Types_Ascii put value) [] (ModelTree.unchanged put value)


args_AsciiCollab_Types_Ascii put value i =
    case value of
        AsciiCollab.Types.Ascii a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.Ascii new))) a0


tree_AsciiCollab_Types_Bounds put value =
    case value of
        AsciiCollab.Types.Bounds _ ->
            ModelTree.variant "Bounds" 1 (args_AsciiCollab_Types_Bounds put value) [] (ModelTree.unchanged put value)


args_AsciiCollab_Types_Bounds put value i =
    case value of
        AsciiCollab.Types.Bounds a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "min", \() -> tree_Coord_Coord (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | min = x1 })) value1.min ), ( "max", \() -> tree_Coord_Coord (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | max = x1 })) value1.max ) ]) (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.Bounds new))) a0


tree_AsciiCollab_Types_Cell put value =
    case value of
        AsciiCollab.Types.Cell _ ->
            ModelTree.variant "Cell" 1 (args_AsciiCollab_Types_Cell put value) [] (ModelTree.unchanged put value)


args_AsciiCollab_Types_Cell put value i =
    case value of
        AsciiCollab.Types.Cell a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "history", \() -> ModelTree.list (\put2 value2 -> ModelTree.fields [ ( "userId", \() -> tree_AsciiCollab_Types_UserId (ModelTree.Put (\x2 -> ModelTree.apply put2 { value2 | userId = x2 })) value2.userId ), ( "position", \() -> ModelTree.int (ModelTree.Put (\x2 -> ModelTree.apply put2 { value2 | position = x2 })) value2.position ), ( "line", \() -> tree_AsciiCollab_Types_Nonempty tree_AsciiCollab_Types_Ascii (ModelTree.Put (\x2 -> ModelTree.apply put2 { value2 | line = x2 })) value2.line ) ]) (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | history = x1 })) value1.history ), ( "undoPoint", \() -> ModelTree.dict ModelTree.int ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | undoPoint = x1 })) value1.undoPoint ) ]) (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.Cell new))) a0


tree_AsciiCollab_Types_Change put value =
    case value of
        AsciiCollab.Types.LocalChange _ ->
            ModelTree.variant "LocalChange" 1 (args_AsciiCollab_Types_Change put value) [] (ModelTree.unchanged put value)

        AsciiCollab.Types.ServerChange _ ->
            ModelTree.variant "ServerChange" 1 (args_AsciiCollab_Types_Change put value) [] (ModelTree.unchanged put value)

        AsciiCollab.Types.ClientChange _ ->
            ModelTree.variant "ClientChange" 1 (args_AsciiCollab_Types_Change put value) [] (ModelTree.unchanged put value)


args_AsciiCollab_Types_Change put value i =
    case value of
        AsciiCollab.Types.LocalChange a0 ->
            tree_AsciiCollab_Types_LocalChange (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.LocalChange new))) a0

        AsciiCollab.Types.ServerChange a0 ->
            tree_AsciiCollab_Types_ServerChange (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.ServerChange new))) a0

        AsciiCollab.Types.ClientChange a0 ->
            tree_AsciiCollab_Types_ClientChange (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.ClientChange new))) a0


tree_AsciiCollab_Types_ClientChange put value =
    case value of
        AsciiCollab.Types.ViewBoundsChange _ _ ->
            ModelTree.variant "ViewBoundsChange" 2 (args_AsciiCollab_Types_ClientChange put value) [] (ModelTree.unchanged put value)


args_AsciiCollab_Types_ClientChange put value i =
    case value of
        AsciiCollab.Types.ViewBoundsChange a0 a1 ->
            case i of
                0 ->
                    tree_AsciiCollab_Types_Bounds (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.ViewBoundsChange new a1))) a0

                _ ->
                    ModelTree.list (ModelTree.tuple2 tree_Coord_Coord tree_AsciiCollab_Types_Cell) (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.ViewBoundsChange a0 new))) a1


tree_AsciiCollab_Types_Frequency put value =
    case value of
        AsciiCollab.Types.Every3Hours ->
            ModelTree.variant "Every3Hours" 0 ModelTree.noChild names_AsciiCollab_Types_Frequency (choose_AsciiCollab_Types_Frequency put)

        AsciiCollab.Types.Every12Hours ->
            ModelTree.variant "Every12Hours" 0 ModelTree.noChild names_AsciiCollab_Types_Frequency (choose_AsciiCollab_Types_Frequency put)

        AsciiCollab.Types.Daily ->
            ModelTree.variant "Daily" 0 ModelTree.noChild names_AsciiCollab_Types_Frequency (choose_AsciiCollab_Types_Frequency put)

        AsciiCollab.Types.Weekly ->
            ModelTree.variant "Weekly" 0 ModelTree.noChild names_AsciiCollab_Types_Frequency (choose_AsciiCollab_Types_Frequency put)

        AsciiCollab.Types.Monthly ->
            ModelTree.variant "Monthly" 0 ModelTree.noChild names_AsciiCollab_Types_Frequency (choose_AsciiCollab_Types_Frequency put)


names_AsciiCollab_Types_Frequency =
    [ "Every3Hours"
    , "Every12Hours"
    , "Daily"
    , "Weekly"
    , "Monthly"
    ]


choose_AsciiCollab_Types_Frequency put i =
    case i of
        0 ->
            ModelTree.apply put AsciiCollab.Types.Every3Hours

        1 ->
            ModelTree.apply put AsciiCollab.Types.Every12Hours

        2 ->
            ModelTree.apply put AsciiCollab.Types.Daily

        3 ->
            ModelTree.apply put AsciiCollab.Types.Weekly

        _ ->
            ModelTree.apply put AsciiCollab.Types.Monthly


tree_AsciiCollab_Types_Grid put value =
    case value of
        AsciiCollab.Types.Grid _ ->
            ModelTree.variant "Grid" 1 (args_AsciiCollab_Types_Grid put value) [] (ModelTree.unchanged put value)


args_AsciiCollab_Types_Grid put value i =
    case value of
        AsciiCollab.Types.Grid a0 ->
            ModelTree.dict (ModelTree.tuple2 ModelTree.int ModelTree.int) tree_AsciiCollab_Types_Cell (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.Grid new))) a0


tree_AsciiCollab_Types_GridChangeData put value =
    ModelTree.record [ "cellPosition", "localPosition", "change", "userId" ] (field_AsciiCollab_Types_GridChangeData put value)


field_AsciiCollab_Types_GridChangeData put value i =
    case i of
        0 ->
            tree_Coord_Coord (ModelTree.Put (\x -> ModelTree.apply put { value | cellPosition = x })) value.cellPosition

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | localPosition = x })) value.localPosition

        2 ->
            tree_AsciiCollab_Types_Nonempty tree_AsciiCollab_Types_Ascii (ModelTree.Put (\x -> ModelTree.apply put { value | change = x })) value.change

        _ ->
            tree_AsciiCollab_Types_UserId (ModelTree.Put (\x -> ModelTree.apply put { value | userId = x })) value.userId


tree_AsciiCollab_Types_LocalChange put value =
    case value of
        AsciiCollab.Types.LocalGridChange _ ->
            ModelTree.variant "LocalGridChange" 1 (args_AsciiCollab_Types_LocalChange put value) names_AsciiCollab_Types_LocalChange (choose_AsciiCollab_Types_LocalChange put)

        AsciiCollab.Types.LocalUndo ->
            ModelTree.variant "LocalUndo" 0 (args_AsciiCollab_Types_LocalChange put value) names_AsciiCollab_Types_LocalChange (choose_AsciiCollab_Types_LocalChange put)

        AsciiCollab.Types.LocalRedo ->
            ModelTree.variant "LocalRedo" 0 (args_AsciiCollab_Types_LocalChange put value) names_AsciiCollab_Types_LocalChange (choose_AsciiCollab_Types_LocalChange put)

        AsciiCollab.Types.LocalAddUndo ->
            ModelTree.variant "LocalAddUndo" 0 (args_AsciiCollab_Types_LocalChange put value) names_AsciiCollab_Types_LocalChange (choose_AsciiCollab_Types_LocalChange put)

        AsciiCollab.Types.LocalHideUser _ _ ->
            ModelTree.variant "LocalHideUser" 2 (args_AsciiCollab_Types_LocalChange put value) names_AsciiCollab_Types_LocalChange (choose_AsciiCollab_Types_LocalChange put)

        AsciiCollab.Types.LocalUnhideUser _ ->
            ModelTree.variant "LocalUnhideUser" 1 (args_AsciiCollab_Types_LocalChange put value) names_AsciiCollab_Types_LocalChange (choose_AsciiCollab_Types_LocalChange put)

        AsciiCollab.Types.LocalToggleUserVisibilityForAll _ ->
            ModelTree.variant "LocalToggleUserVisibilityForAll" 1 (args_AsciiCollab_Types_LocalChange put value) names_AsciiCollab_Types_LocalChange (choose_AsciiCollab_Types_LocalChange put)


args_AsciiCollab_Types_LocalChange put value i =
    case value of
        AsciiCollab.Types.LocalGridChange a0 ->
            tree_AsciiCollab_Types_LocalGridChangeData (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.LocalGridChange new))) a0

        AsciiCollab.Types.LocalUndo ->
            ModelTree.noChild i

        AsciiCollab.Types.LocalRedo ->
            ModelTree.noChild i

        AsciiCollab.Types.LocalAddUndo ->
            ModelTree.noChild i

        AsciiCollab.Types.LocalHideUser a0 a1 ->
            case i of
                0 ->
                    tree_AsciiCollab_Types_UserId (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.LocalHideUser new a1))) a0

                _ ->
                    tree_Coord_Coord (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.LocalHideUser a0 new))) a1

        AsciiCollab.Types.LocalUnhideUser a0 ->
            tree_AsciiCollab_Types_UserId (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.LocalUnhideUser new))) a0

        AsciiCollab.Types.LocalToggleUserVisibilityForAll a0 ->
            tree_AsciiCollab_Types_UserId (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.LocalToggleUserVisibilityForAll new))) a0


names_AsciiCollab_Types_LocalChange =
    [ "LocalUndo"
    , "LocalRedo"
    , "LocalAddUndo"
    ]


choose_AsciiCollab_Types_LocalChange put i =
    case i of
        0 ->
            ModelTree.apply put AsciiCollab.Types.LocalUndo

        1 ->
            ModelTree.apply put AsciiCollab.Types.LocalRedo

        _ ->
            ModelTree.apply put AsciiCollab.Types.LocalAddUndo


tree_AsciiCollab_Types_LocalGridChangeData put value =
    ModelTree.record [ "cellPosition", "localPosition", "change" ] (field_AsciiCollab_Types_LocalGridChangeData put value)


field_AsciiCollab_Types_LocalGridChangeData put value i =
    case i of
        0 ->
            tree_Coord_Coord (ModelTree.Put (\x -> ModelTree.apply put { value | cellPosition = x })) value.cellPosition

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | localPosition = x })) value.localPosition

        _ ->
            tree_AsciiCollab_Types_Nonempty tree_AsciiCollab_Types_Ascii (ModelTree.Put (\x -> ModelTree.apply put { value | change = x })) value.change


tree_AsciiCollab_Types_Nonempty tree_a put value =
    case value of
        AsciiCollab.Types.Nonempty _ _ ->
            ModelTree.variant "Nonempty" 2 (args_AsciiCollab_Types_Nonempty tree_a put value) [] (ModelTree.unchanged put value)


args_AsciiCollab_Types_Nonempty tree_a put value i =
    case value of
        AsciiCollab.Types.Nonempty a0 a1 ->
            case i of
                0 ->
                    tree_a (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.Nonempty new a1))) a0

                _ ->
                    ModelTree.list tree_a (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.Nonempty a0 new))) a1


tree_AsciiCollab_Types_ServerChange put value =
    case value of
        AsciiCollab.Types.ServerGridChange _ ->
            ModelTree.variant "ServerGridChange" 1 (args_AsciiCollab_Types_ServerChange put value) [] (ModelTree.unchanged put value)

        AsciiCollab.Types.ServerUndoPoint _ ->
            ModelTree.variant "ServerUndoPoint" 1 (args_AsciiCollab_Types_ServerChange put value) [] (ModelTree.unchanged put value)

        AsciiCollab.Types.ServerToggleUserVisibilityForAll _ ->
            ModelTree.variant "ServerToggleUserVisibilityForAll" 1 (args_AsciiCollab_Types_ServerChange put value) [] (ModelTree.unchanged put value)


args_AsciiCollab_Types_ServerChange put value i =
    case value of
        AsciiCollab.Types.ServerGridChange a0 ->
            tree_AsciiCollab_Types_GridChangeData (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.ServerGridChange new))) a0

        AsciiCollab.Types.ServerUndoPoint a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "userId", \() -> tree_AsciiCollab_Types_UserId (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | userId = x1 })) value1.userId ), ( "undoPoints", \() -> ModelTree.dict (ModelTree.tuple2 ModelTree.int ModelTree.int) ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | undoPoints = x1 })) value1.undoPoints ) ]) (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.ServerUndoPoint new))) a0

        AsciiCollab.Types.ServerToggleUserVisibilityForAll a0 ->
            tree_AsciiCollab_Types_UserId (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.ServerToggleUserVisibilityForAll new))) a0


tree_AsciiCollab_Types_Tool put value =
    case value of
        AsciiCollab.Types.DragTool ->
            ModelTree.variant "DragTool" 0 ModelTree.noChild names_AsciiCollab_Types_Tool (choose_AsciiCollab_Types_Tool put)

        AsciiCollab.Types.SelectTool ->
            ModelTree.variant "SelectTool" 0 ModelTree.noChild names_AsciiCollab_Types_Tool (choose_AsciiCollab_Types_Tool put)

        AsciiCollab.Types.HighlightTool ->
            ModelTree.variant "HighlightTool" 0 ModelTree.noChild names_AsciiCollab_Types_Tool (choose_AsciiCollab_Types_Tool put)


names_AsciiCollab_Types_Tool =
    [ "DragTool"
    , "SelectTool"
    , "HighlightTool"
    ]


choose_AsciiCollab_Types_Tool put i =
    case i of
        0 ->
            ModelTree.apply put AsciiCollab.Types.DragTool

        1 ->
            ModelTree.apply put AsciiCollab.Types.SelectTool

        _ ->
            ModelTree.apply put AsciiCollab.Types.HighlightTool


tree_AsciiCollab_Types_UiId put value =
    case value of
        AsciiCollab.Types.GridArea ->
            ModelTree.variant "GridArea" 0 (args_AsciiCollab_Types_UiId put value) names_AsciiCollab_Types_UiId (choose_AsciiCollab_Types_UiId put)

        AsciiCollab.Types.ZoomButton _ ->
            ModelTree.variant "ZoomButton" 1 (args_AsciiCollab_Types_UiId put value) names_AsciiCollab_Types_UiId (choose_AsciiCollab_Types_UiId put)

        AsciiCollab.Types.ToolButton _ ->
            ModelTree.variant "ToolButton" 1 (args_AsciiCollab_Types_UiId put value) names_AsciiCollab_Types_UiId (choose_AsciiCollab_Types_UiId put)

        AsciiCollab.Types.UndoButton ->
            ModelTree.variant "UndoButton" 0 (args_AsciiCollab_Types_UiId put value) names_AsciiCollab_Types_UiId (choose_AsciiCollab_Types_UiId put)

        AsciiCollab.Types.RedoButton ->
            ModelTree.variant "RedoButton" 0 (args_AsciiCollab_Types_UiId put value) names_AsciiCollab_Types_UiId (choose_AsciiCollab_Types_UiId put)

        AsciiCollab.Types.CopyButton ->
            ModelTree.variant "CopyButton" 0 (args_AsciiCollab_Types_UiId put value) names_AsciiCollab_Types_UiId (choose_AsciiCollab_Types_UiId put)

        AsciiCollab.Types.CutButton ->
            ModelTree.variant "CutButton" 0 (args_AsciiCollab_Types_UiId put value) names_AsciiCollab_Types_UiId (choose_AsciiCollab_Types_UiId put)

        AsciiCollab.Types.YouTag ->
            ModelTree.variant "YouTag" 0 (args_AsciiCollab_Types_UiId put value) names_AsciiCollab_Types_UiId (choose_AsciiCollab_Types_UiId put)

        AsciiCollab.Types.UnhideButton _ ->
            ModelTree.variant "UnhideButton" 1 (args_AsciiCollab_Types_UiId put value) names_AsciiCollab_Types_UiId (choose_AsciiCollab_Types_UiId put)

        AsciiCollab.Types.HideButton _ ->
            ModelTree.variant "HideButton" 1 (args_AsciiCollab_Types_UiId put value) names_AsciiCollab_Types_UiId (choose_AsciiCollab_Types_UiId put)

        AsciiCollab.Types.NotifyBackdrop ->
            ModelTree.variant "NotifyBackdrop" 0 (args_AsciiCollab_Types_UiId put value) names_AsciiCollab_Types_UiId (choose_AsciiCollab_Types_UiId put)

        AsciiCollab.Types.NotifyForm ->
            ModelTree.variant "NotifyForm" 0 (args_AsciiCollab_Types_UiId put value) names_AsciiCollab_Types_UiId (choose_AsciiCollab_Types_UiId put)

        AsciiCollab.Types.EmailInput ->
            ModelTree.variant "EmailInput" 0 (args_AsciiCollab_Types_UiId put value) names_AsciiCollab_Types_UiId (choose_AsciiCollab_Types_UiId put)

        AsciiCollab.Types.FrequencyButton _ ->
            ModelTree.variant "FrequencyButton" 1 (args_AsciiCollab_Types_UiId put value) names_AsciiCollab_Types_UiId (choose_AsciiCollab_Types_UiId put)

        AsciiCollab.Types.SubmitButton ->
            ModelTree.variant "SubmitButton" 0 (args_AsciiCollab_Types_UiId put value) names_AsciiCollab_Types_UiId (choose_AsciiCollab_Types_UiId put)

        AsciiCollab.Types.CancelButton ->
            ModelTree.variant "CancelButton" 0 (args_AsciiCollab_Types_UiId put value) names_AsciiCollab_Types_UiId (choose_AsciiCollab_Types_UiId put)


args_AsciiCollab_Types_UiId put value i =
    case value of
        AsciiCollab.Types.GridArea ->
            ModelTree.noChild i

        AsciiCollab.Types.ZoomButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.ZoomButton new))) a0

        AsciiCollab.Types.ToolButton a0 ->
            tree_AsciiCollab_Types_Tool (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.ToolButton new))) a0

        AsciiCollab.Types.UndoButton ->
            ModelTree.noChild i

        AsciiCollab.Types.RedoButton ->
            ModelTree.noChild i

        AsciiCollab.Types.CopyButton ->
            ModelTree.noChild i

        AsciiCollab.Types.CutButton ->
            ModelTree.noChild i

        AsciiCollab.Types.YouTag ->
            ModelTree.noChild i

        AsciiCollab.Types.UnhideButton a0 ->
            tree_AsciiCollab_Types_UserId (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.UnhideButton new))) a0

        AsciiCollab.Types.HideButton a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "userId", \() -> tree_AsciiCollab_Types_UserId (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | userId = x1 })) value1.userId ), ( "at", \() -> tree_Coord_Coord (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | at = x1 })) value1.at ) ]) (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.HideButton new))) a0

        AsciiCollab.Types.NotifyBackdrop ->
            ModelTree.noChild i

        AsciiCollab.Types.NotifyForm ->
            ModelTree.noChild i

        AsciiCollab.Types.EmailInput ->
            ModelTree.noChild i

        AsciiCollab.Types.FrequencyButton a0 ->
            tree_AsciiCollab_Types_Frequency (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.FrequencyButton new))) a0

        AsciiCollab.Types.SubmitButton ->
            ModelTree.noChild i

        AsciiCollab.Types.CancelButton ->
            ModelTree.noChild i


names_AsciiCollab_Types_UiId =
    [ "GridArea"
    , "UndoButton"
    , "RedoButton"
    , "CopyButton"
    , "CutButton"
    , "YouTag"
    , "NotifyBackdrop"
    , "NotifyForm"
    , "EmailInput"
    , "SubmitButton"
    , "CancelButton"
    ]


choose_AsciiCollab_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put AsciiCollab.Types.GridArea

        1 ->
            ModelTree.apply put AsciiCollab.Types.UndoButton

        2 ->
            ModelTree.apply put AsciiCollab.Types.RedoButton

        3 ->
            ModelTree.apply put AsciiCollab.Types.CopyButton

        4 ->
            ModelTree.apply put AsciiCollab.Types.CutButton

        5 ->
            ModelTree.apply put AsciiCollab.Types.YouTag

        6 ->
            ModelTree.apply put AsciiCollab.Types.NotifyBackdrop

        7 ->
            ModelTree.apply put AsciiCollab.Types.NotifyForm

        8 ->
            ModelTree.apply put AsciiCollab.Types.EmailInput

        9 ->
            ModelTree.apply put AsciiCollab.Types.SubmitButton

        _ ->
            ModelTree.apply put AsciiCollab.Types.CancelButton


tree_AsciiCollab_Types_UserId put value =
    case value of
        AsciiCollab.Types.UserId _ ->
            ModelTree.variant "UserId" 1 (args_AsciiCollab_Types_UserId put value) [] (ModelTree.unchanged put value)


args_AsciiCollab_Types_UserId put value i =
    case value of
        AsciiCollab.Types.UserId a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AsciiCollab.Types.UserId new))) a0


tree_AtChat_CallVideoId put value =
    ModelTree.record [ "sender", "source" ] (field_AtChat_CallVideoId put value)


field_AtChat_CallVideoId put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | sender = x })) value.sender

        _ ->
            ModelTree.opaqueTree "AtChat.CallVideoSource" (ModelTree.Put (\x -> ModelTree.apply put { value | source = x })) value.source


tree_AtChat_Content put value =
    tree_AtChat_Message_MessageContent tree_AtChat_Id_Id tree_AtChat_Id_Id put value


tree_AtChat_Decrypted put value =
    ModelTree.seqDict tree_AtChat_Encryption_EncryptedData (ModelTree.maybe tree_AtChat_Content) put value


tree_AtChat_Model put value =
    ModelTree.record [ "connection", "clientId", "sessionCookie", "nextSeq", "unacked", "lastSent", "now", "state", "email", "code", "name", "showingSidebar", "lastTypingSent", "search", "toggledServers", "privateKeyDraft", "privateKey", "privateKeyError", "dmKeys", "decrypted", "ivCounter", "pictures", "pictureCounter", "uploadCounter", "call", "lamderaId", "callVoices", "callSound", "callVideos", "callVideoCounter", "bigCallVideo", "microphone" ] (field_AtChat_Model put value)


field_AtChat_Model put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "AtChat.Connection" (ModelTree.Put (\x -> ModelTree.apply put { value | connection = x })) value.connection

        1 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | clientId = x })) value.clientId

        2 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | sessionCookie = x })) value.sessionCookie

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | nextSeq = x })) value.nextSeq

        4 ->
            ModelTree.list (\put1 value1 -> ModelTree.fields [ ( "seq", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | seq = x1 })) value1.seq ), ( "data", \() -> ModelTree.bytes (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | data = x1 })) value1.data ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | unacked = x })) value.unacked

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | lastSent = x })) value.lastSent

        6 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | now = x })) value.now

        7 ->
            ModelTree.opaqueTree "AtChat.State" (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state

        8 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | email = x })) value.email

        9 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | code = x })) value.code

        10 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        11 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | showingSidebar = x })) value.showingSidebar

        12 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | lastTypingSent = x })) value.lastTypingSent

        13 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | search = x })) value.search

        14 ->
            ModelTree.seqSet tree_AtChat_Id_AnyGuildId (ModelTree.Put (\x -> ModelTree.apply put { value | toggledServers = x })) value.toggledServers

        15 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | privateKeyDraft = x })) value.privateKeyDraft

        16 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | privateKey = x })) value.privateKey

        17 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | privateKeyError = x })) value.privateKeyError

        18 ->
            ModelTree.seqDict ModelTree.int ModelTree.bytes (ModelTree.Put (\x -> ModelTree.apply put { value | dmKeys = x })) value.dmKeys

        19 ->
            ModelTree.seqDict ModelTree.int tree_AtChat_Decrypted (ModelTree.Put (\x -> ModelTree.apply put { value | decrypted = x })) value.decrypted

        20 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | ivCounter = x })) value.ivCounter

        21 ->
            ModelTree.seqDict ModelTree.string (\put1 value1 -> ModelTree.fields [ ( "number", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | number = x1 })) value1.number ), ( "state", \() -> tree_AtChat_PictureState (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | state = x1 })) value1.state ), ( "key", \() -> ModelTree.maybe ModelTree.bytes (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | key = x1 })) value1.key ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | pictures = x })) value.pictures

        22 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | pictureCounter = x })) value.pictureCounter

        23 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | uploadCounter = x })) value.uploadCounter

        24 ->
            ModelTree.maybe tree_AtChat_Call_CallId (ModelTree.Put (\x -> ModelTree.apply put { value | call = x })) value.call

        25 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | lamderaId = x })) value.lamderaId

        26 ->
            ModelTree.seqDict ModelTree.string (\put1 value1 -> ModelTree.fields [ ( "decoder", \() -> tree_Opus_Decoder (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | decoder = x1 })) value1.decoder ), ( "playsUntil", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | playsUntil = x1 })) value1.playsUntil ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | callVoices = x })) value.callVoices

        27 ->
            ModelTree.list (\put1 value1 -> ModelTree.fields [ ( "startAt", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | startAt = x1 })) value1.startAt ), ( "source", \() -> ModelTree.opaqueTree "Audio.Source" (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | source = x1 })) value1.source ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | callSound = x })) value.callSound

        28 ->
            ModelTree.seqDict tree_AtChat_CallVideoId (ModelTree.opaqueTree "LiveVideo.LiveVideo") (ModelTree.Put (\x -> ModelTree.apply put { value | callVideos = x })) value.callVideos

        29 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | callVideoCounter = x })) value.callVideoCounter

        30 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | bigCallVideo = x })) value.bigCallVideo

        _ ->
            ModelTree.opaqueTree "AtChat.MicrophoneState" (ModelTree.Put (\x -> ModelTree.apply put { value | microphone = x })) value.microphone


tree_AtChat_PictureState put value =
    case value of
        AtChat.PictureLoading ->
            ModelTree.variant "PictureLoading" 0 (args_AtChat_PictureState put value) names_AtChat_PictureState (choose_AtChat_PictureState put)

        AtChat.PictureLoaded _ ->
            ModelTree.variant "PictureLoaded" 1 (args_AtChat_PictureState put value) names_AtChat_PictureState (choose_AtChat_PictureState put)

        AtChat.PictureFailed ->
            ModelTree.variant "PictureFailed" 0 (args_AtChat_PictureState put value) names_AtChat_PictureState (choose_AtChat_PictureState put)


args_AtChat_PictureState put value i =
    case value of
        AtChat.PictureLoading ->
            ModelTree.noChild i

        AtChat.PictureLoaded a0 ->
            tree_WebViewer_Picture_Stored (ModelTree.Put (\new -> ModelTree.apply put (AtChat.PictureLoaded new))) a0

        AtChat.PictureFailed ->
            ModelTree.noChild i


names_AtChat_PictureState =
    [ "PictureLoading"
    , "PictureFailed"
    ]


choose_AtChat_PictureState put i =
    case i of
        0 ->
            ModelTree.apply put AtChat.PictureLoading

        _ ->
            ModelTree.apply put AtChat.PictureFailed


tree_AtChat_Call_CallId put value =
    case value of
        AtChat.Call.DmRoomId _ ->
            ModelTree.variant "DmRoomId" 1 (args_AtChat_Call_CallId put value) [] (ModelTree.unchanged put value)

        AtChat.Call.GuildRoomId _ ->
            ModelTree.variant "GuildRoomId" 1 (args_AtChat_Call_CallId put value) [] (ModelTree.unchanged put value)


args_AtChat_Call_CallId put value i =
    case value of
        AtChat.Call.DmRoomId a0 ->
            tree_AtChat_Id_Viewing_DmId (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Call.DmRoomId new))) a0

        AtChat.Call.GuildRoomId a0 ->
            tree_AtChat_Id_Viewing_ChannelId (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Call.GuildRoomId new))) a0


tree_AtChat_Discord_Id put value =
    case value of
        AtChat.Discord.Id _ ->
            ModelTree.variant "Id" 1 (args_AtChat_Discord_Id put value) [] (ModelTree.unchanged put value)


args_AtChat_Discord_Id put value i =
    case value of
        AtChat.Discord.Id a0 ->
            tree_AtChat_UInt64_UInt64 (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Discord.Id new))) a0


tree_AtChat_Effect_Time_Posix put value =
    ModelTree.posix put value


tree_AtChat_Embed_Embed put value =
    case value of
        AtChat.Embed.EmbedLoading ->
            ModelTree.variant "EmbedLoading" 0 (args_AtChat_Embed_Embed put value) names_AtChat_Embed_Embed (choose_AtChat_Embed_Embed put)

        AtChat.Embed.EmbedLoaded _ ->
            ModelTree.variant "EmbedLoaded" 1 (args_AtChat_Embed_Embed put value) names_AtChat_Embed_Embed (choose_AtChat_Embed_Embed put)


args_AtChat_Embed_Embed put value i =
    case value of
        AtChat.Embed.EmbedLoading ->
            ModelTree.noChild i

        AtChat.Embed.EmbedLoaded a0 ->
            tree_AtChat_Embed_EmbedData (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Embed.EmbedLoaded new))) a0


names_AtChat_Embed_Embed =
    [ "EmbedLoading"
    ]


choose_AtChat_Embed_Embed put _ =
    ModelTree.apply put AtChat.Embed.EmbedLoading


tree_AtChat_Embed_EmbedData put value =
    ModelTree.record [ "title", "image", "description", "createdAt" ] (field_AtChat_Embed_EmbedData put value)


field_AtChat_Embed_EmbedData put value i =
    case i of
        0 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        1 ->
            ModelTree.maybe tree_AtChat_Embed_EmbedImageData (ModelTree.Put (\x -> ModelTree.apply put { value | image = x })) value.image

        2 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | description = x })) value.description

        _ ->
            ModelTree.maybe tree_AtChat_Effect_Time_Posix (ModelTree.Put (\x -> ModelTree.apply put { value | createdAt = x })) value.createdAt


tree_AtChat_Embed_EmbedImageData put value =
    ModelTree.record [ "url", "imageSize", "format" ] (field_AtChat_Embed_EmbedImageData put value)


field_AtChat_Embed_EmbedImageData put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | url = x })) value.url

        1 ->
            tree_Coord_Coord (ModelTree.Put (\x -> ModelTree.apply put { value | imageSize = x })) value.imageSize

        _ ->
            ModelTree.maybe tree_AtChat_Embed_EmbedImageFormat (ModelTree.Put (\x -> ModelTree.apply put { value | format = x })) value.format


tree_AtChat_Embed_EmbedImageFormat put value =
    case value of
        AtChat.Embed.Png ->
            ModelTree.variant "Png" 0 ModelTree.noChild names_AtChat_Embed_EmbedImageFormat (choose_AtChat_Embed_EmbedImageFormat put)

        AtChat.Embed.Jpeg ->
            ModelTree.variant "Jpeg" 0 ModelTree.noChild names_AtChat_Embed_EmbedImageFormat (choose_AtChat_Embed_EmbedImageFormat put)

        AtChat.Embed.Gif ->
            ModelTree.variant "Gif" 0 ModelTree.noChild names_AtChat_Embed_EmbedImageFormat (choose_AtChat_Embed_EmbedImageFormat put)

        AtChat.Embed.WebP ->
            ModelTree.variant "WebP" 0 ModelTree.noChild names_AtChat_Embed_EmbedImageFormat (choose_AtChat_Embed_EmbedImageFormat put)

        AtChat.Embed.Pnm ->
            ModelTree.variant "Pnm" 0 ModelTree.noChild names_AtChat_Embed_EmbedImageFormat (choose_AtChat_Embed_EmbedImageFormat put)

        AtChat.Embed.Tiff ->
            ModelTree.variant "Tiff" 0 ModelTree.noChild names_AtChat_Embed_EmbedImageFormat (choose_AtChat_Embed_EmbedImageFormat put)

        AtChat.Embed.Tga ->
            ModelTree.variant "Tga" 0 ModelTree.noChild names_AtChat_Embed_EmbedImageFormat (choose_AtChat_Embed_EmbedImageFormat put)

        AtChat.Embed.Dds ->
            ModelTree.variant "Dds" 0 ModelTree.noChild names_AtChat_Embed_EmbedImageFormat (choose_AtChat_Embed_EmbedImageFormat put)

        AtChat.Embed.Bmp ->
            ModelTree.variant "Bmp" 0 ModelTree.noChild names_AtChat_Embed_EmbedImageFormat (choose_AtChat_Embed_EmbedImageFormat put)

        AtChat.Embed.Ico ->
            ModelTree.variant "Ico" 0 ModelTree.noChild names_AtChat_Embed_EmbedImageFormat (choose_AtChat_Embed_EmbedImageFormat put)

        AtChat.Embed.Hdr ->
            ModelTree.variant "Hdr" 0 ModelTree.noChild names_AtChat_Embed_EmbedImageFormat (choose_AtChat_Embed_EmbedImageFormat put)

        AtChat.Embed.OpenExr ->
            ModelTree.variant "OpenExr" 0 ModelTree.noChild names_AtChat_Embed_EmbedImageFormat (choose_AtChat_Embed_EmbedImageFormat put)

        AtChat.Embed.Farbfeld ->
            ModelTree.variant "Farbfeld" 0 ModelTree.noChild names_AtChat_Embed_EmbedImageFormat (choose_AtChat_Embed_EmbedImageFormat put)

        AtChat.Embed.Avif ->
            ModelTree.variant "Avif" 0 ModelTree.noChild names_AtChat_Embed_EmbedImageFormat (choose_AtChat_Embed_EmbedImageFormat put)

        AtChat.Embed.Qoi ->
            ModelTree.variant "Qoi" 0 ModelTree.noChild names_AtChat_Embed_EmbedImageFormat (choose_AtChat_Embed_EmbedImageFormat put)


names_AtChat_Embed_EmbedImageFormat =
    [ "Png"
    , "Jpeg"
    , "Gif"
    , "WebP"
    , "Pnm"
    , "Tiff"
    , "Tga"
    , "Dds"
    , "Bmp"
    , "Ico"
    , "Hdr"
    , "OpenExr"
    , "Farbfeld"
    , "Avif"
    , "Qoi"
    ]


choose_AtChat_Embed_EmbedImageFormat put i =
    case i of
        0 ->
            ModelTree.apply put AtChat.Embed.Png

        1 ->
            ModelTree.apply put AtChat.Embed.Jpeg

        2 ->
            ModelTree.apply put AtChat.Embed.Gif

        3 ->
            ModelTree.apply put AtChat.Embed.WebP

        4 ->
            ModelTree.apply put AtChat.Embed.Pnm

        5 ->
            ModelTree.apply put AtChat.Embed.Tiff

        6 ->
            ModelTree.apply put AtChat.Embed.Tga

        7 ->
            ModelTree.apply put AtChat.Embed.Dds

        8 ->
            ModelTree.apply put AtChat.Embed.Bmp

        9 ->
            ModelTree.apply put AtChat.Embed.Ico

        10 ->
            ModelTree.apply put AtChat.Embed.Hdr

        11 ->
            ModelTree.apply put AtChat.Embed.OpenExr

        12 ->
            ModelTree.apply put AtChat.Embed.Farbfeld

        13 ->
            ModelTree.apply put AtChat.Embed.Avif

        _ ->
            ModelTree.apply put AtChat.Embed.Qoi


tree_AtChat_Encryption_EncryptedData put value =
    case value of
        AtChat.Encryption.EncryptedData _ ->
            ModelTree.variant "EncryptedData" 1 (args_AtChat_Encryption_EncryptedData put value) [] (ModelTree.unchanged put value)


args_AtChat_Encryption_EncryptedData put value i =
    case value of
        AtChat.Encryption.EncryptedData a0 ->
            ModelTree.bytes (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Encryption.EncryptedData new))) a0


tree_AtChat_FileName_FileName put value =
    case value of
        AtChat.FileName.FileName _ ->
            ModelTree.variant "FileName" 1 (args_AtChat_FileName_FileName put value) [] (ModelTree.unchanged put value)


args_AtChat_FileName_FileName put value i =
    case value of
        AtChat.FileName.FileName a0 ->
            tree_NonemptyString_NonemptyString (ModelTree.Put (\new -> ModelTree.apply put (AtChat.FileName.FileName new))) a0


tree_AtChat_FileStatus_AesPrivateKey put value =
    case value of
        AtChat.FileStatus.AesPrivateKey _ ->
            ModelTree.variant "AesPrivateKey" 1 (args_AtChat_FileStatus_AesPrivateKey put value) [] (ModelTree.unchanged put value)


args_AtChat_FileStatus_AesPrivateKey put value i =
    case value of
        AtChat.FileStatus.AesPrivateKey a0 ->
            ModelTree.bytes (ModelTree.Put (\new -> ModelTree.apply put (AtChat.FileStatus.AesPrivateKey new))) a0


tree_AtChat_FileStatus_Attachment put value =
    case value of
        AtChat.FileStatus.Stored _ ->
            ModelTree.variant "Stored" 1 (args_AtChat_FileStatus_Attachment put value) [] (ModelTree.unchanged put value)

        AtChat.FileStatus.PeerToPeer _ ->
            ModelTree.variant "PeerToPeer" 1 (args_AtChat_FileStatus_Attachment put value) [] (ModelTree.unchanged put value)


args_AtChat_FileStatus_Attachment put value i =
    case value of
        AtChat.FileStatus.Stored a0 ->
            tree_AtChat_FileStatus_FileData (ModelTree.Put (\new -> ModelTree.apply put (AtChat.FileStatus.Stored new))) a0

        AtChat.FileStatus.PeerToPeer a0 ->
            tree_AtChat_FileStatus_PeerToPeerFile (ModelTree.Put (\new -> ModelTree.apply put (AtChat.FileStatus.PeerToPeer new))) a0


tree_AtChat_FileStatus_ContentType put value =
    case value of
        AtChat.FileStatus.ContentType _ ->
            ModelTree.variant "ContentType" 1 (args_AtChat_FileStatus_ContentType put value) [] (ModelTree.unchanged put value)


args_AtChat_FileStatus_ContentType put value i =
    case value of
        AtChat.FileStatus.ContentType a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.FileStatus.ContentType new))) a0


tree_AtChat_FileStatus_EncryptedThumbnail put value =
    case value of
        AtChat.FileStatus.NoEncryptedThumbnail ->
            ModelTree.variant "NoEncryptedThumbnail" 0 ModelTree.noChild names_AtChat_FileStatus_EncryptedThumbnail (choose_AtChat_FileStatus_EncryptedThumbnail put)

        AtChat.FileStatus.HasEncryptedThumbnail ->
            ModelTree.variant "HasEncryptedThumbnail" 0 ModelTree.noChild names_AtChat_FileStatus_EncryptedThumbnail (choose_AtChat_FileStatus_EncryptedThumbnail put)


names_AtChat_FileStatus_EncryptedThumbnail =
    [ "NoEncryptedThumbnail"
    , "HasEncryptedThumbnail"
    ]


choose_AtChat_FileStatus_EncryptedThumbnail put i =
    case i of
        0 ->
            ModelTree.apply put AtChat.FileStatus.NoEncryptedThumbnail

        _ ->
            ModelTree.apply put AtChat.FileStatus.HasEncryptedThumbnail


tree_AtChat_FileStatus_ExposureTime put value =
    ModelTree.record [ "numerator", "denominator" ] (field_AtChat_FileStatus_ExposureTime put value)


field_AtChat_FileStatus_ExposureTime put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | numerator = x })) value.numerator

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | denominator = x })) value.denominator


tree_AtChat_FileStatus_FileData put value =
    ModelTree.record [ "fileName", "fileSize", "metadata", "contentType", "fileHash", "isEncrypted" ] (field_AtChat_FileStatus_FileData put value)


field_AtChat_FileStatus_FileData put value i =
    case i of
        0 ->
            tree_AtChat_FileName_FileName (ModelTree.Put (\x -> ModelTree.apply put { value | fileName = x })) value.fileName

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | fileSize = x })) value.fileSize

        2 ->
            ModelTree.maybe tree_AtChat_FileStatus_FileMetadata (ModelTree.Put (\x -> ModelTree.apply put { value | metadata = x })) value.metadata

        3 ->
            tree_AtChat_FileStatus_ContentType (ModelTree.Put (\x -> ModelTree.apply put { value | contentType = x })) value.contentType

        4 ->
            tree_AtChat_FileStatus_FileHash (ModelTree.Put (\x -> ModelTree.apply put { value | fileHash = x })) value.fileHash

        _ ->
            tree_AtChat_FileStatus_IsEncrypted (ModelTree.Put (\x -> ModelTree.apply put { value | isEncrypted = x })) value.isEncrypted


tree_AtChat_FileStatus_FileHash put value =
    case value of
        AtChat.FileStatus.FileHash _ ->
            ModelTree.variant "FileHash" 1 (args_AtChat_FileStatus_FileHash put value) [] (ModelTree.unchanged put value)


args_AtChat_FileStatus_FileHash put value i =
    case value of
        AtChat.FileStatus.FileHash a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (AtChat.FileStatus.FileHash new))) a0


tree_AtChat_FileStatus_FileMetadata put value =
    case value of
        AtChat.FileStatus.FileMetadata_Image _ ->
            ModelTree.variant "FileMetadata_Image" 1 (args_AtChat_FileStatus_FileMetadata put value) [] (ModelTree.unchanged put value)

        AtChat.FileStatus.FileMetadata_Video _ ->
            ModelTree.variant "FileMetadata_Video" 1 (args_AtChat_FileStatus_FileMetadata put value) [] (ModelTree.unchanged put value)


args_AtChat_FileStatus_FileMetadata put value i =
    case value of
        AtChat.FileStatus.FileMetadata_Image a0 ->
            tree_AtChat_FileStatus_ImageMetadata (ModelTree.Put (\new -> ModelTree.apply put (AtChat.FileStatus.FileMetadata_Image new))) a0

        AtChat.FileStatus.FileMetadata_Video a0 ->
            tree_AtChat_FileStatus_VideoMetadata (ModelTree.Put (\new -> ModelTree.apply put (AtChat.FileStatus.FileMetadata_Video new))) a0


tree_AtChat_FileStatus_ImageMetadata put value =
    ModelTree.record [ "imageSize", "orientation", "gpsLocation", "cameraOwner", "exposureTime", "fNumber", "focalLength", "isoSpeedRating", "make", "model", "software", "userComment" ] (field_AtChat_FileStatus_ImageMetadata put value)


field_AtChat_FileStatus_ImageMetadata put value i =
    case i of
        0 ->
            tree_Coord_Coord (ModelTree.Put (\x -> ModelTree.apply put { value | imageSize = x })) value.imageSize

        1 ->
            ModelTree.maybe tree_AtChat_FileStatus_Orientation (ModelTree.Put (\x -> ModelTree.apply put { value | orientation = x })) value.orientation

        2 ->
            ModelTree.maybe tree_AtChat_FileStatus_Location (ModelTree.Put (\x -> ModelTree.apply put { value | gpsLocation = x })) value.gpsLocation

        3 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | cameraOwner = x })) value.cameraOwner

        4 ->
            ModelTree.maybe tree_AtChat_FileStatus_ExposureTime (ModelTree.Put (\x -> ModelTree.apply put { value | exposureTime = x })) value.exposureTime

        5 ->
            ModelTree.maybe tree_AtChat_SafeFloat_SafeFloat (ModelTree.Put (\x -> ModelTree.apply put { value | fNumber = x })) value.fNumber

        6 ->
            ModelTree.maybe tree_AtChat_SafeFloat_SafeFloat (ModelTree.Put (\x -> ModelTree.apply put { value | focalLength = x })) value.focalLength

        7 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | isoSpeedRating = x })) value.isoSpeedRating

        8 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | make = x })) value.make

        9 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | model = x })) value.model

        10 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | software = x })) value.software

        _ ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | userComment = x })) value.userComment


tree_AtChat_FileStatus_IsEncrypted put value =
    case value of
        AtChat.FileStatus.IsNotEncrypted ->
            ModelTree.variant "IsNotEncrypted" 0 (args_AtChat_FileStatus_IsEncrypted put value) names_AtChat_FileStatus_IsEncrypted (choose_AtChat_FileStatus_IsEncrypted put)

        AtChat.FileStatus.IsEncrypted _ _ ->
            ModelTree.variant "IsEncrypted" 2 (args_AtChat_FileStatus_IsEncrypted put value) names_AtChat_FileStatus_IsEncrypted (choose_AtChat_FileStatus_IsEncrypted put)


args_AtChat_FileStatus_IsEncrypted put value i =
    case value of
        AtChat.FileStatus.IsNotEncrypted ->
            ModelTree.noChild i

        AtChat.FileStatus.IsEncrypted a0 a1 ->
            case i of
                0 ->
                    tree_AtChat_FileStatus_AesPrivateKey (ModelTree.Put (\new -> ModelTree.apply put (AtChat.FileStatus.IsEncrypted new a1))) a0

                _ ->
                    tree_AtChat_FileStatus_EncryptedThumbnail (ModelTree.Put (\new -> ModelTree.apply put (AtChat.FileStatus.IsEncrypted a0 new))) a1


names_AtChat_FileStatus_IsEncrypted =
    [ "IsNotEncrypted"
    ]


choose_AtChat_FileStatus_IsEncrypted put _ =
    ModelTree.apply put AtChat.FileStatus.IsNotEncrypted


tree_AtChat_FileStatus_Location put value =
    ModelTree.record [ "lat", "lon" ] (field_AtChat_FileStatus_Location put value)


field_AtChat_FileStatus_Location put value i =
    case i of
        0 ->
            tree_AtChat_SafeFloat_SafeFloat (ModelTree.Put (\x -> ModelTree.apply put { value | lat = x })) value.lat

        _ ->
            tree_AtChat_SafeFloat_SafeFloat (ModelTree.Put (\x -> ModelTree.apply put { value | lon = x })) value.lon


tree_AtChat_FileStatus_Orientation put value =
    case value of
        AtChat.FileStatus.NoChange ->
            ModelTree.variant "NoChange" 0 ModelTree.noChild names_AtChat_FileStatus_Orientation (choose_AtChat_FileStatus_Orientation put)

        AtChat.FileStatus.Rotation90 ->
            ModelTree.variant "Rotation90" 0 ModelTree.noChild names_AtChat_FileStatus_Orientation (choose_AtChat_FileStatus_Orientation put)

        AtChat.FileStatus.Rotation180 ->
            ModelTree.variant "Rotation180" 0 ModelTree.noChild names_AtChat_FileStatus_Orientation (choose_AtChat_FileStatus_Orientation put)

        AtChat.FileStatus.Rotation270 ->
            ModelTree.variant "Rotation270" 0 ModelTree.noChild names_AtChat_FileStatus_Orientation (choose_AtChat_FileStatus_Orientation put)

        AtChat.FileStatus.Mirrored ->
            ModelTree.variant "Mirrored" 0 ModelTree.noChild names_AtChat_FileStatus_Orientation (choose_AtChat_FileStatus_Orientation put)

        AtChat.FileStatus.MirroredRotation90 ->
            ModelTree.variant "MirroredRotation90" 0 ModelTree.noChild names_AtChat_FileStatus_Orientation (choose_AtChat_FileStatus_Orientation put)

        AtChat.FileStatus.MirroredRotation180 ->
            ModelTree.variant "MirroredRotation180" 0 ModelTree.noChild names_AtChat_FileStatus_Orientation (choose_AtChat_FileStatus_Orientation put)

        AtChat.FileStatus.MirroredRotation270 ->
            ModelTree.variant "MirroredRotation270" 0 ModelTree.noChild names_AtChat_FileStatus_Orientation (choose_AtChat_FileStatus_Orientation put)


names_AtChat_FileStatus_Orientation =
    [ "NoChange"
    , "Rotation90"
    , "Rotation180"
    , "Rotation270"
    , "Mirrored"
    , "MirroredRotation90"
    , "MirroredRotation180"
    , "MirroredRotation270"
    ]


choose_AtChat_FileStatus_Orientation put i =
    case i of
        0 ->
            ModelTree.apply put AtChat.FileStatus.NoChange

        1 ->
            ModelTree.apply put AtChat.FileStatus.Rotation90

        2 ->
            ModelTree.apply put AtChat.FileStatus.Rotation180

        3 ->
            ModelTree.apply put AtChat.FileStatus.Rotation270

        4 ->
            ModelTree.apply put AtChat.FileStatus.Mirrored

        5 ->
            ModelTree.apply put AtChat.FileStatus.MirroredRotation90

        6 ->
            ModelTree.apply put AtChat.FileStatus.MirroredRotation180

        _ ->
            ModelTree.apply put AtChat.FileStatus.MirroredRotation270


tree_AtChat_FileStatus_PeerToPeerFile put value =
    ModelTree.record [ "fileName", "fileSize", "contentType", "peerToPeerId" ] (field_AtChat_FileStatus_PeerToPeerFile put value)


field_AtChat_FileStatus_PeerToPeerFile put value i =
    case i of
        0 ->
            tree_AtChat_FileName_FileName (ModelTree.Put (\x -> ModelTree.apply put { value | fileName = x })) value.fileName

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | fileSize = x })) value.fileSize

        2 ->
            tree_AtChat_FileStatus_ContentType (ModelTree.Put (\x -> ModelTree.apply put { value | contentType = x })) value.contentType

        _ ->
            tree_AtChat_FileStatus_PeerToPeerId (ModelTree.Put (\x -> ModelTree.apply put { value | peerToPeerId = x })) value.peerToPeerId


tree_AtChat_FileStatus_PeerToPeerId put value =
    case value of
        AtChat.FileStatus.PeerToPeerId _ ->
            ModelTree.variant "PeerToPeerId" 1 (args_AtChat_FileStatus_PeerToPeerId put value) [] (ModelTree.unchanged put value)


args_AtChat_FileStatus_PeerToPeerId put value i =
    case value of
        AtChat.FileStatus.PeerToPeerId a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (AtChat.FileStatus.PeerToPeerId new))) a0


tree_AtChat_FileStatus_VideoMetadata put value =
    ModelTree.record [ "videoSize", "createdAt", "orientation", "codec", "title", "gpsLocation", "duration" ] (field_AtChat_FileStatus_VideoMetadata put value)


field_AtChat_FileStatus_VideoMetadata put value i =
    case i of
        0 ->
            tree_Coord_Coord (ModelTree.Put (\x -> ModelTree.apply put { value | videoSize = x })) value.videoSize

        1 ->
            ModelTree.maybe tree_AtChat_Effect_Time_Posix (ModelTree.Put (\x -> ModelTree.apply put { value | createdAt = x })) value.createdAt

        2 ->
            tree_AtChat_FileStatus_Orientation (ModelTree.Put (\x -> ModelTree.apply put { value | orientation = x })) value.orientation

        3 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | codec = x })) value.codec

        4 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        5 ->
            ModelTree.maybe tree_AtChat_FileStatus_Location (ModelTree.Put (\x -> ModelTree.apply put { value | gpsLocation = x })) value.gpsLocation

        _ ->
            ModelTree.maybe (ModelTree.quantity ModelTree.float) (ModelTree.Put (\x -> ModelTree.apply put { value | duration = x })) value.duration


tree_AtChat_Id_AnyGuildId put value =
    case value of
        AtChat.Id.AnyGuild_Guild _ ->
            ModelTree.variant "AnyGuild_Guild" 1 (args_AtChat_Id_AnyGuildId put value) [] (ModelTree.unchanged put value)

        AtChat.Id.AnyGuild_Discord _ ->
            ModelTree.variant "AnyGuild_Discord" 1 (args_AtChat_Id_AnyGuildId put value) [] (ModelTree.unchanged put value)

        AtChat.Id.AnyGuild_Slack _ ->
            ModelTree.variant "AnyGuild_Slack" 1 (args_AtChat_Id_AnyGuildId put value) [] (ModelTree.unchanged put value)


args_AtChat_Id_AnyGuildId put value i =
    case value of
        AtChat.Id.AnyGuild_Guild a0 ->
            tree_AtChat_Id_Id (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Id.AnyGuild_Guild new))) a0

        AtChat.Id.AnyGuild_Discord a0 ->
            tree_AtChat_Discord_Id (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Id.AnyGuild_Discord new))) a0

        AtChat.Id.AnyGuild_Slack a0 ->
            tree_AtChat_Slack_Id (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Id.AnyGuild_Slack new))) a0


tree_AtChat_Id_AnyGuildOrDmId put value =
    case value of
        AtChat.Id.GuildOrDmId _ ->
            ModelTree.variant "GuildOrDmId" 1 (args_AtChat_Id_AnyGuildOrDmId put value) [] (ModelTree.unchanged put value)

        AtChat.Id.DiscordGuildOrDmId _ ->
            ModelTree.variant "DiscordGuildOrDmId" 1 (args_AtChat_Id_AnyGuildOrDmId put value) [] (ModelTree.unchanged put value)

        AtChat.Id.SlackGuildOrDmId _ ->
            ModelTree.variant "SlackGuildOrDmId" 1 (args_AtChat_Id_AnyGuildOrDmId put value) [] (ModelTree.unchanged put value)


args_AtChat_Id_AnyGuildOrDmId put value i =
    case value of
        AtChat.Id.GuildOrDmId a0 ->
            tree_AtChat_Id_GuildOrDmId (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Id.GuildOrDmId new))) a0

        AtChat.Id.DiscordGuildOrDmId a0 ->
            tree_AtChat_Id_DiscordGuildOrDmId (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Id.DiscordGuildOrDmId new))) a0

        AtChat.Id.SlackGuildOrDmId a0 ->
            tree_AtChat_Id_SlackGuildOrDmId (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Id.SlackGuildOrDmId new))) a0


tree_AtChat_Id_DiscordGuildOrDmId put value =
    case value of
        AtChat.Id.DiscordGuildOrDmId_Guild _ ->
            ModelTree.variant "DiscordGuildOrDmId_Guild" 1 (args_AtChat_Id_DiscordGuildOrDmId put value) [] (ModelTree.unchanged put value)

        AtChat.Id.DiscordGuildOrDmId_Dm _ ->
            ModelTree.variant "DiscordGuildOrDmId_Dm" 1 (args_AtChat_Id_DiscordGuildOrDmId put value) [] (ModelTree.unchanged put value)


args_AtChat_Id_DiscordGuildOrDmId put value i =
    case value of
        AtChat.Id.DiscordGuildOrDmId_Guild a0 ->
            tree_AtChat_Id_Viewing_DiscordChannelId (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Id.DiscordGuildOrDmId_Guild new))) a0

        AtChat.Id.DiscordGuildOrDmId_Dm a0 ->
            tree_AtChat_Id_Viewing_DiscordDmId (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Id.DiscordGuildOrDmId_Dm new))) a0


tree_AtChat_Id_GuildOrDmId put value =
    case value of
        AtChat.Id.GuildOrDmId_Guild _ ->
            ModelTree.variant "GuildOrDmId_Guild" 1 (args_AtChat_Id_GuildOrDmId put value) [] (ModelTree.unchanged put value)

        AtChat.Id.GuildOrDmId_Dm _ ->
            ModelTree.variant "GuildOrDmId_Dm" 1 (args_AtChat_Id_GuildOrDmId put value) [] (ModelTree.unchanged put value)


args_AtChat_Id_GuildOrDmId put value i =
    case value of
        AtChat.Id.GuildOrDmId_Guild a0 ->
            tree_AtChat_Id_Viewing_ChannelId (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Id.GuildOrDmId_Guild new))) a0

        AtChat.Id.GuildOrDmId_Dm a0 ->
            tree_AtChat_Id_Viewing_DmId (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Id.GuildOrDmId_Dm new))) a0


tree_AtChat_Id_Id put value =
    case value of
        AtChat.Id.Id _ ->
            ModelTree.variant "Id" 1 (args_AtChat_Id_Id put value) [] (ModelTree.unchanged put value)


args_AtChat_Id_Id put value i =
    case value of
        AtChat.Id.Id a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Id.Id new))) a0


tree_AtChat_Id_SlackGuildOrDmId put value =
    case value of
        AtChat.Id.SlackGuildOrDmId_Workspace _ ->
            ModelTree.variant "SlackGuildOrDmId_Workspace" 1 (args_AtChat_Id_SlackGuildOrDmId put value) [] (ModelTree.unchanged put value)

        AtChat.Id.SlackGuildOrDmId_Dm _ ->
            ModelTree.variant "SlackGuildOrDmId_Dm" 1 (args_AtChat_Id_SlackGuildOrDmId put value) [] (ModelTree.unchanged put value)


args_AtChat_Id_SlackGuildOrDmId put value i =
    case value of
        AtChat.Id.SlackGuildOrDmId_Workspace a0 ->
            tree_AtChat_Id_Viewing_SlackChannelId (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Id.SlackGuildOrDmId_Workspace new))) a0

        AtChat.Id.SlackGuildOrDmId_Dm a0 ->
            tree_AtChat_Id_Viewing_SlackDmId (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Id.SlackGuildOrDmId_Dm new))) a0


tree_AtChat_Id_Viewing_ChannelId put value =
    ModelTree.record [ "guildId", "channelId" ] (field_AtChat_Id_Viewing_ChannelId put value)


field_AtChat_Id_Viewing_ChannelId put value i =
    case i of
        0 ->
            tree_AtChat_Id_Id (ModelTree.Put (\x -> ModelTree.apply put { value | guildId = x })) value.guildId

        _ ->
            tree_AtChat_Id_Id (ModelTree.Put (\x -> ModelTree.apply put { value | channelId = x })) value.channelId


tree_AtChat_Id_Viewing_DiscordChannelId put value =
    ModelTree.record [ "guildId", "channelId", "currentUserId" ] (field_AtChat_Id_Viewing_DiscordChannelId put value)


field_AtChat_Id_Viewing_DiscordChannelId put value i =
    case i of
        0 ->
            tree_AtChat_Discord_Id (ModelTree.Put (\x -> ModelTree.apply put { value | guildId = x })) value.guildId

        1 ->
            tree_AtChat_Discord_Id (ModelTree.Put (\x -> ModelTree.apply put { value | channelId = x })) value.channelId

        _ ->
            tree_AtChat_Discord_Id (ModelTree.Put (\x -> ModelTree.apply put { value | currentUserId = x })) value.currentUserId


tree_AtChat_Id_Viewing_DiscordDmId put value =
    ModelTree.record [ "currentUserId", "channelId" ] (field_AtChat_Id_Viewing_DiscordDmId put value)


field_AtChat_Id_Viewing_DiscordDmId put value i =
    case i of
        0 ->
            tree_AtChat_Discord_Id (ModelTree.Put (\x -> ModelTree.apply put { value | currentUserId = x })) value.currentUserId

        _ ->
            tree_AtChat_Discord_Id (ModelTree.Put (\x -> ModelTree.apply put { value | channelId = x })) value.channelId


tree_AtChat_Id_Viewing_DmId put value =
    ModelTree.record [ "otherUserId" ] (field_AtChat_Id_Viewing_DmId put value)


field_AtChat_Id_Viewing_DmId put value _ =
    tree_AtChat_Id_Id (ModelTree.Put (\x -> ModelTree.apply put { value | otherUserId = x })) value.otherUserId


tree_AtChat_Id_Viewing_SlackChannelId put value =
    ModelTree.record [ "teamId", "channelId", "currentUserId" ] (field_AtChat_Id_Viewing_SlackChannelId put value)


field_AtChat_Id_Viewing_SlackChannelId put value i =
    case i of
        0 ->
            tree_AtChat_Slack_Id (ModelTree.Put (\x -> ModelTree.apply put { value | teamId = x })) value.teamId

        1 ->
            tree_AtChat_Slack_Id (ModelTree.Put (\x -> ModelTree.apply put { value | channelId = x })) value.channelId

        _ ->
            tree_AtChat_Slack_Id (ModelTree.Put (\x -> ModelTree.apply put { value | currentUserId = x })) value.currentUserId


tree_AtChat_Id_Viewing_SlackDmId put value =
    ModelTree.record [ "currentUserId", "channelId" ] (field_AtChat_Id_Viewing_SlackDmId put value)


field_AtChat_Id_Viewing_SlackDmId put value i =
    case i of
        0 ->
            tree_AtChat_Slack_Id (ModelTree.Put (\x -> ModelTree.apply put { value | currentUserId = x })) value.currentUserId

        _ ->
            tree_AtChat_Slack_Id (ModelTree.Put (\x -> ModelTree.apply put { value | channelId = x })) value.channelId


tree_AtChat_Message_MessageContent tree_userId tree_channelId put value =
    ModelTree.record [ "content", "embeds", "attachedFiles" ] (field_AtChat_Message_MessageContent tree_userId tree_channelId put value)


field_AtChat_Message_MessageContent tree_userId tree_channelId put value i =
    case i of
        0 ->
            tree_Nonempty_Nonempty (tree_AtChat_RichText_RichText tree_userId tree_channelId) (ModelTree.Put (\x -> ModelTree.apply put { value | content = x })) value.content

        1 ->
            ModelTree.array tree_AtChat_Embed_Embed (ModelTree.Put (\x -> ModelTree.apply put { value | embeds = x })) value.embeds

        _ ->
            ModelTree.seqDict tree_AtChat_Id_Id tree_AtChat_FileStatus_Attachment (ModelTree.Put (\x -> ModelTree.apply put { value | attachedFiles = x })) value.attachedFiles


tree_AtChat_RichText_EscapedChar put value =
    case value of
        AtChat.RichText.EscapedSquareBracket ->
            ModelTree.variant "EscapedSquareBracket" 0 ModelTree.noChild names_AtChat_RichText_EscapedChar (choose_AtChat_RichText_EscapedChar put)

        AtChat.RichText.EscapedBackslash ->
            ModelTree.variant "EscapedBackslash" 0 ModelTree.noChild names_AtChat_RichText_EscapedChar (choose_AtChat_RichText_EscapedChar put)

        AtChat.RichText.EscapedBacktick ->
            ModelTree.variant "EscapedBacktick" 0 ModelTree.noChild names_AtChat_RichText_EscapedChar (choose_AtChat_RichText_EscapedChar put)

        AtChat.RichText.EscapedAtSymbol ->
            ModelTree.variant "EscapedAtSymbol" 0 ModelTree.noChild names_AtChat_RichText_EscapedChar (choose_AtChat_RichText_EscapedChar put)

        AtChat.RichText.EscapedBold ->
            ModelTree.variant "EscapedBold" 0 ModelTree.noChild names_AtChat_RichText_EscapedChar (choose_AtChat_RichText_EscapedChar put)

        AtChat.RichText.EscapedItalic ->
            ModelTree.variant "EscapedItalic" 0 ModelTree.noChild names_AtChat_RichText_EscapedChar (choose_AtChat_RichText_EscapedChar put)

        AtChat.RichText.EscapedStrikethrough ->
            ModelTree.variant "EscapedStrikethrough" 0 ModelTree.noChild names_AtChat_RichText_EscapedChar (choose_AtChat_RichText_EscapedChar put)

        AtChat.RichText.EscapedSpoilered ->
            ModelTree.variant "EscapedSpoilered" 0 ModelTree.noChild names_AtChat_RichText_EscapedChar (choose_AtChat_RichText_EscapedChar put)


names_AtChat_RichText_EscapedChar =
    [ "EscapedSquareBracket"
    , "EscapedBackslash"
    , "EscapedBacktick"
    , "EscapedAtSymbol"
    , "EscapedBold"
    , "EscapedItalic"
    , "EscapedStrikethrough"
    , "EscapedSpoilered"
    ]


choose_AtChat_RichText_EscapedChar put i =
    case i of
        0 ->
            ModelTree.apply put AtChat.RichText.EscapedSquareBracket

        1 ->
            ModelTree.apply put AtChat.RichText.EscapedBackslash

        2 ->
            ModelTree.apply put AtChat.RichText.EscapedBacktick

        3 ->
            ModelTree.apply put AtChat.RichText.EscapedAtSymbol

        4 ->
            ModelTree.apply put AtChat.RichText.EscapedBold

        5 ->
            ModelTree.apply put AtChat.RichText.EscapedItalic

        6 ->
            ModelTree.apply put AtChat.RichText.EscapedStrikethrough

        _ ->
            ModelTree.apply put AtChat.RichText.EscapedSpoilered


tree_AtChat_RichText_HasLeadingLineBreak put value =
    case value of
        AtChat.RichText.HasLeadingLineBreak ->
            ModelTree.variant "HasLeadingLineBreak" 0 ModelTree.noChild names_AtChat_RichText_HasLeadingLineBreak (choose_AtChat_RichText_HasLeadingLineBreak put)

        AtChat.RichText.NoLeadingLineBreak ->
            ModelTree.variant "NoLeadingLineBreak" 0 ModelTree.noChild names_AtChat_RichText_HasLeadingLineBreak (choose_AtChat_RichText_HasLeadingLineBreak put)


names_AtChat_RichText_HasLeadingLineBreak =
    [ "HasLeadingLineBreak"
    , "NoLeadingLineBreak"
    ]


choose_AtChat_RichText_HasLeadingLineBreak put i =
    case i of
        0 ->
            ModelTree.apply put AtChat.RichText.HasLeadingLineBreak

        _ ->
            ModelTree.apply put AtChat.RichText.NoLeadingLineBreak


tree_AtChat_RichText_HeadingLevel put value =
    case value of
        AtChat.RichText.H1 ->
            ModelTree.variant "H1" 0 ModelTree.noChild names_AtChat_RichText_HeadingLevel (choose_AtChat_RichText_HeadingLevel put)

        AtChat.RichText.H2 ->
            ModelTree.variant "H2" 0 ModelTree.noChild names_AtChat_RichText_HeadingLevel (choose_AtChat_RichText_HeadingLevel put)

        AtChat.RichText.H3 ->
            ModelTree.variant "H3" 0 ModelTree.noChild names_AtChat_RichText_HeadingLevel (choose_AtChat_RichText_HeadingLevel put)

        AtChat.RichText.Small ->
            ModelTree.variant "Small" 0 ModelTree.noChild names_AtChat_RichText_HeadingLevel (choose_AtChat_RichText_HeadingLevel put)


names_AtChat_RichText_HeadingLevel =
    [ "H1"
    , "H2"
    , "H3"
    , "Small"
    ]


choose_AtChat_RichText_HeadingLevel put i =
    case i of
        0 ->
            ModelTree.apply put AtChat.RichText.H1

        1 ->
            ModelTree.apply put AtChat.RichText.H2

        2 ->
            ModelTree.apply put AtChat.RichText.H3

        _ ->
            ModelTree.apply put AtChat.RichText.Small


tree_AtChat_RichText_Language put value =
    case value of
        AtChat.RichText.Language _ ->
            ModelTree.variant "Language" 1 (args_AtChat_RichText_Language put value) names_AtChat_RichText_Language (choose_AtChat_RichText_Language put)

        AtChat.RichText.NoLanguage ->
            ModelTree.variant "NoLanguage" 0 (args_AtChat_RichText_Language put value) names_AtChat_RichText_Language (choose_AtChat_RichText_Language put)


args_AtChat_RichText_Language put value i =
    case value of
        AtChat.RichText.Language a0 ->
            tree_NonemptyString_NonemptyString (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.Language new))) a0

        AtChat.RichText.NoLanguage ->
            ModelTree.noChild i


names_AtChat_RichText_Language =
    [ "NoLanguage"
    ]


choose_AtChat_RichText_Language put _ =
    ModelTree.apply put AtChat.RichText.NoLanguage


tree_AtChat_RichText_RichText tree_userId tree_channelId put value =
    case value of
        AtChat.RichText.UserMention _ ->
            ModelTree.variant "UserMention" 1 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.ChannelMention _ _ ->
            ModelTree.variant "ChannelMention" 2 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.NormalText _ _ ->
            ModelTree.variant "NormalText" 2 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.Bold _ ->
            ModelTree.variant "Bold" 1 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.Italic _ ->
            ModelTree.variant "Italic" 1 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.Underline _ ->
            ModelTree.variant "Underline" 1 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.Strikethrough _ ->
            ModelTree.variant "Strikethrough" 1 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.Spoiler _ ->
            ModelTree.variant "Spoiler" 1 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.BlockQuote _ _ ->
            ModelTree.variant "BlockQuote" 2 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.Heading _ _ _ ->
            ModelTree.variant "Heading" 3 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.Hyperlink _ ->
            ModelTree.variant "Hyperlink" 1 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.MarkdownLink _ _ ->
            ModelTree.variant "MarkdownLink" 2 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.InlineCode _ _ ->
            ModelTree.variant "InlineCode" 2 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.CodeBlock _ _ ->
            ModelTree.variant "CodeBlock" 2 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.AttachedFile _ ->
            ModelTree.variant "AttachedFile" 1 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.EscapedChar _ ->
            ModelTree.variant "EscapedChar" 1 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.Sticker _ ->
            ModelTree.variant "Sticker" 1 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.CustomEmoji _ ->
            ModelTree.variant "CustomEmoji" 1 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.BulletPoint _ _ ->
            ModelTree.variant "BulletPoint" 2 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)

        AtChat.RichText.Timestamp _ ->
            ModelTree.variant "Timestamp" 1 (args_AtChat_RichText_RichText tree_userId tree_channelId put value) [] (ModelTree.unchanged put value)


args_AtChat_RichText_RichText tree_userId tree_channelId put value i =
    case value of
        AtChat.RichText.UserMention a0 ->
            tree_userId (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.UserMention new))) a0

        AtChat.RichText.ChannelMention a0 a1 ->
            case i of
                0 ->
                    tree_channelId (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.ChannelMention new a1))) a0

                _ ->
                    ModelTree.maybe tree_AtChat_Id_Id (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.ChannelMention a0 new))) a1

        AtChat.RichText.NormalText a0 a1 ->
            case i of
                0 ->
                    ModelTree.char (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.NormalText new a1))) a0

                _ ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.NormalText a0 new))) a1

        AtChat.RichText.Bold a0 ->
            tree_Nonempty_Nonempty (tree_AtChat_RichText_RichText tree_userId tree_channelId) (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.Bold new))) a0

        AtChat.RichText.Italic a0 ->
            tree_Nonempty_Nonempty (tree_AtChat_RichText_RichText tree_userId tree_channelId) (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.Italic new))) a0

        AtChat.RichText.Underline a0 ->
            tree_Nonempty_Nonempty (tree_AtChat_RichText_RichText tree_userId tree_channelId) (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.Underline new))) a0

        AtChat.RichText.Strikethrough a0 ->
            tree_Nonempty_Nonempty (tree_AtChat_RichText_RichText tree_userId tree_channelId) (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.Strikethrough new))) a0

        AtChat.RichText.Spoiler a0 ->
            tree_Nonempty_Nonempty (tree_AtChat_RichText_RichText tree_userId tree_channelId) (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.Spoiler new))) a0

        AtChat.RichText.BlockQuote a0 a1 ->
            case i of
                0 ->
                    tree_AtChat_RichText_HasLeadingLineBreak (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.BlockQuote new a1))) a0

                _ ->
                    ModelTree.list (tree_AtChat_RichText_RichText tree_userId tree_channelId) (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.BlockQuote a0 new))) a1

        AtChat.RichText.Heading a0 a1 a2 ->
            case i of
                0 ->
                    tree_AtChat_RichText_HeadingLevel (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.Heading new a1 a2))) a0

                1 ->
                    tree_AtChat_RichText_HasLeadingLineBreak (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.Heading a0 new a2))) a1

                _ ->
                    tree_Nonempty_Nonempty (tree_AtChat_RichText_RichText tree_userId tree_channelId) (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.Heading a0 a1 new))) a2

        AtChat.RichText.Hyperlink a0 ->
            tree_AtChat_Url_Url (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.Hyperlink new))) a0

        AtChat.RichText.MarkdownLink a0 a1 ->
            case i of
                0 ->
                    tree_NonemptyString_NonemptyString (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.MarkdownLink new a1))) a0

                _ ->
                    tree_AtChat_Url_Url (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.MarkdownLink a0 new))) a1

        AtChat.RichText.InlineCode a0 a1 ->
            case i of
                0 ->
                    ModelTree.char (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.InlineCode new a1))) a0

                _ ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.InlineCode a0 new))) a1

        AtChat.RichText.CodeBlock a0 a1 ->
            case i of
                0 ->
                    tree_AtChat_RichText_Language (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.CodeBlock new a1))) a0

                _ ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.CodeBlock a0 new))) a1

        AtChat.RichText.AttachedFile a0 ->
            tree_AtChat_Id_Id (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.AttachedFile new))) a0

        AtChat.RichText.EscapedChar a0 ->
            tree_AtChat_RichText_EscapedChar (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.EscapedChar new))) a0

        AtChat.RichText.Sticker a0 ->
            tree_AtChat_Id_Id (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.Sticker new))) a0

        AtChat.RichText.CustomEmoji a0 ->
            tree_AtChat_Id_Id (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.CustomEmoji new))) a0

        AtChat.RichText.BulletPoint a0 a1 ->
            case i of
                0 ->
                    tree_AtChat_RichText_HasLeadingLineBreak (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.BulletPoint new a1))) a0

                _ ->
                    tree_Nonempty_Nonempty (ModelTree.list (tree_AtChat_RichText_RichText tree_userId tree_channelId)) (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.BulletPoint a0 new))) a1

        AtChat.RichText.Timestamp a0 ->
            tree_AtChat_TimeInMinutes_TimeInMinutes (ModelTree.Put (\new -> ModelTree.apply put (AtChat.RichText.Timestamp new))) a0


tree_AtChat_SafeFloat_SafeFloat put value =
    case value of
        AtChat.SafeFloat.SafeFloat _ ->
            ModelTree.variant "SafeFloat" 1 (args_AtChat_SafeFloat_SafeFloat put value) [] (ModelTree.unchanged put value)


args_AtChat_SafeFloat_SafeFloat put value i =
    case value of
        AtChat.SafeFloat.SafeFloat a0 ->
            ModelTree.float (ModelTree.Put (\new -> ModelTree.apply put (AtChat.SafeFloat.SafeFloat new))) a0


tree_AtChat_Slack_Id put value =
    case value of
        AtChat.Slack.Id _ ->
            ModelTree.variant "Id" 1 (args_AtChat_Slack_Id put value) [] (ModelTree.unchanged put value)


args_AtChat_Slack_Id put value i =
    case value of
        AtChat.Slack.Id a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Slack.Id new))) a0


tree_AtChat_TimeInMinutes_TimeInMinutes put value =
    case value of
        AtChat.TimeInMinutes.TimeInMinutes _ ->
            ModelTree.variant "TimeInMinutes" 1 (args_AtChat_TimeInMinutes_TimeInMinutes put value) [] (ModelTree.unchanged put value)


args_AtChat_TimeInMinutes_TimeInMinutes put value i =
    case value of
        AtChat.TimeInMinutes.TimeInMinutes a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.TimeInMinutes.TimeInMinutes new))) a0


tree_AtChat_Types_UiId put value =
    case value of
        AtChat.Types.EmailInput ->
            ModelTree.variant "EmailInput" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.CodeInput ->
            ModelTree.variant "CodeInput" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.NameInput ->
            ModelTree.variant "NameInput" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.SubmitButton ->
            ModelTree.variant "SubmitButton" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.StartOverButton ->
            ModelTree.variant "StartOverButton" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.ConversationButton _ ->
            ModelTree.variant "ConversationButton" 1 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.ServerButton _ ->
            ModelTree.variant "ServerButton" 1 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.BackButton ->
            ModelTree.variant "BackButton" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.OlderMessagesButton ->
            ModelTree.variant "OlderMessagesButton" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.MessageInput ->
            ModelTree.variant "MessageInput" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.SendButton ->
            ModelTree.variant "SendButton" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.CancelButton ->
            ModelTree.variant "CancelButton" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.SidebarViewport ->
            ModelTree.variant "SidebarViewport" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.MessagesViewport ->
            ModelTree.variant "MessagesViewport" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.MessageLink _ ->
            ModelTree.variant "MessageLink" 1 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.MessageHover _ ->
            ModelTree.variant "MessageHover" 1 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.ReplyButton _ ->
            ModelTree.variant "ReplyButton" 1 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.ThreadButton _ ->
            ModelTree.variant "ThreadButton" 1 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.EditButton _ ->
            ModelTree.variant "EditButton" 1 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.DeleteButton _ ->
            ModelTree.variant "DeleteButton" 1 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.QuickReaction _ _ ->
            ModelTree.variant "QuickReaction" 2 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.ReactionButton _ _ ->
            ModelTree.variant "ReactionButton" 2 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.PictureButton _ _ ->
            ModelTree.variant "PictureButton" 2 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.SearchInput ->
            ModelTree.variant "SearchInput" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.ThreadListButton _ _ ->
            ModelTree.variant "ThreadListButton" 2 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.PrivateKeyInput ->
            ModelTree.variant "PrivateKeyInput" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.PrivateKeyButton ->
            ModelTree.variant "PrivateKeyButton" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.AcceptE2eeButton ->
            ModelTree.variant "AcceptE2eeButton" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.DeclineE2eeButton ->
            ModelTree.variant "DeclineE2eeButton" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.CancelE2eeButton ->
            ModelTree.variant "CancelE2eeButton" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.RequestE2eeButton ->
            ModelTree.variant "RequestE2eeButton" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.AttachButton ->
            ModelTree.variant "AttachButton" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.RemoveAttachmentButton _ ->
            ModelTree.variant "RemoveAttachmentButton" 1 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.CallButton ->
            ModelTree.variant "CallButton" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.MicrophoneButton ->
            ModelTree.variant "MicrophoneButton" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.CallVideoButton _ ->
            ModelTree.variant "CallVideoButton" 1 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.EditInput ->
            ModelTree.variant "EditInput" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.SaveEditButton ->
            ModelTree.variant "SaveEditButton" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.CancelEditButton ->
            ModelTree.variant "CancelEditButton" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.JumpButton _ _ ->
            ModelTree.variant "JumpButton" 2 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.AuthorButton _ ->
            ModelTree.variant "AuthorButton" 1 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.CopyButton _ ->
            ModelTree.variant "CopyButton" 1 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.UnreadButton _ ->
            ModelTree.variant "UnreadButton" 1 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.SuggestionButton _ ->
            ModelTree.variant "SuggestionButton" 1 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)

        AtChat.Types.NewMessagesButton ->
            ModelTree.variant "NewMessagesButton" 0 (args_AtChat_Types_UiId put value) names_AtChat_Types_UiId (choose_AtChat_Types_UiId put)


args_AtChat_Types_UiId put value i =
    case value of
        AtChat.Types.EmailInput ->
            ModelTree.noChild i

        AtChat.Types.CodeInput ->
            ModelTree.noChild i

        AtChat.Types.NameInput ->
            ModelTree.noChild i

        AtChat.Types.SubmitButton ->
            ModelTree.noChild i

        AtChat.Types.StartOverButton ->
            ModelTree.noChild i

        AtChat.Types.ConversationButton a0 ->
            tree_AtChat_Id_AnyGuildOrDmId (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.ConversationButton new))) a0

        AtChat.Types.ServerButton a0 ->
            tree_AtChat_Id_AnyGuildId (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.ServerButton new))) a0

        AtChat.Types.BackButton ->
            ModelTree.noChild i

        AtChat.Types.OlderMessagesButton ->
            ModelTree.noChild i

        AtChat.Types.MessageInput ->
            ModelTree.noChild i

        AtChat.Types.SendButton ->
            ModelTree.noChild i

        AtChat.Types.CancelButton ->
            ModelTree.noChild i

        AtChat.Types.SidebarViewport ->
            ModelTree.noChild i

        AtChat.Types.MessagesViewport ->
            ModelTree.noChild i

        AtChat.Types.MessageLink a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.MessageLink new))) a0

        AtChat.Types.MessageHover a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.MessageHover new))) a0

        AtChat.Types.ReplyButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.ReplyButton new))) a0

        AtChat.Types.ThreadButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.ThreadButton new))) a0

        AtChat.Types.EditButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.EditButton new))) a0

        AtChat.Types.DeleteButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.DeleteButton new))) a0

        AtChat.Types.QuickReaction a0 a1 ->
            case i of
                0 ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.QuickReaction new a1))) a0

                _ ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.QuickReaction a0 new))) a1

        AtChat.Types.ReactionButton a0 a1 ->
            case i of
                0 ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.ReactionButton new a1))) a0

                _ ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.ReactionButton a0 new))) a1

        AtChat.Types.PictureButton a0 a1 ->
            case i of
                0 ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.PictureButton new a1))) a0

                _ ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.PictureButton a0 new))) a1

        AtChat.Types.SearchInput ->
            ModelTree.noChild i

        AtChat.Types.ThreadListButton a0 a1 ->
            case i of
                0 ->
                    tree_AtChat_Id_AnyGuildOrDmId (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.ThreadListButton new a1))) a0

                _ ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.ThreadListButton a0 new))) a1

        AtChat.Types.PrivateKeyInput ->
            ModelTree.noChild i

        AtChat.Types.PrivateKeyButton ->
            ModelTree.noChild i

        AtChat.Types.AcceptE2eeButton ->
            ModelTree.noChild i

        AtChat.Types.DeclineE2eeButton ->
            ModelTree.noChild i

        AtChat.Types.CancelE2eeButton ->
            ModelTree.noChild i

        AtChat.Types.RequestE2eeButton ->
            ModelTree.noChild i

        AtChat.Types.AttachButton ->
            ModelTree.noChild i

        AtChat.Types.RemoveAttachmentButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.RemoveAttachmentButton new))) a0

        AtChat.Types.CallButton ->
            ModelTree.noChild i

        AtChat.Types.MicrophoneButton ->
            ModelTree.noChild i

        AtChat.Types.CallVideoButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.CallVideoButton new))) a0

        AtChat.Types.EditInput ->
            ModelTree.noChild i

        AtChat.Types.SaveEditButton ->
            ModelTree.noChild i

        AtChat.Types.CancelEditButton ->
            ModelTree.noChild i

        AtChat.Types.JumpButton a0 a1 ->
            case i of
                0 ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.JumpButton new a1))) a0

                _ ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.JumpButton a0 new))) a1

        AtChat.Types.AuthorButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.AuthorButton new))) a0

        AtChat.Types.CopyButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.CopyButton new))) a0

        AtChat.Types.UnreadButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.UnreadButton new))) a0

        AtChat.Types.SuggestionButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (AtChat.Types.SuggestionButton new))) a0

        AtChat.Types.NewMessagesButton ->
            ModelTree.noChild i


names_AtChat_Types_UiId =
    [ "EmailInput"
    , "CodeInput"
    , "NameInput"
    , "SubmitButton"
    , "StartOverButton"
    , "BackButton"
    , "OlderMessagesButton"
    , "MessageInput"
    , "SendButton"
    , "CancelButton"
    , "SidebarViewport"
    , "MessagesViewport"
    , "SearchInput"
    , "PrivateKeyInput"
    , "PrivateKeyButton"
    , "AcceptE2eeButton"
    , "DeclineE2eeButton"
    , "CancelE2eeButton"
    , "RequestE2eeButton"
    , "AttachButton"
    , "CallButton"
    , "MicrophoneButton"
    , "EditInput"
    , "SaveEditButton"
    , "CancelEditButton"
    , "NewMessagesButton"
    ]


choose_AtChat_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put AtChat.Types.EmailInput

        1 ->
            ModelTree.apply put AtChat.Types.CodeInput

        2 ->
            ModelTree.apply put AtChat.Types.NameInput

        3 ->
            ModelTree.apply put AtChat.Types.SubmitButton

        4 ->
            ModelTree.apply put AtChat.Types.StartOverButton

        5 ->
            ModelTree.apply put AtChat.Types.BackButton

        6 ->
            ModelTree.apply put AtChat.Types.OlderMessagesButton

        7 ->
            ModelTree.apply put AtChat.Types.MessageInput

        8 ->
            ModelTree.apply put AtChat.Types.SendButton

        9 ->
            ModelTree.apply put AtChat.Types.CancelButton

        10 ->
            ModelTree.apply put AtChat.Types.SidebarViewport

        11 ->
            ModelTree.apply put AtChat.Types.MessagesViewport

        12 ->
            ModelTree.apply put AtChat.Types.SearchInput

        13 ->
            ModelTree.apply put AtChat.Types.PrivateKeyInput

        14 ->
            ModelTree.apply put AtChat.Types.PrivateKeyButton

        15 ->
            ModelTree.apply put AtChat.Types.AcceptE2eeButton

        16 ->
            ModelTree.apply put AtChat.Types.DeclineE2eeButton

        17 ->
            ModelTree.apply put AtChat.Types.CancelE2eeButton

        18 ->
            ModelTree.apply put AtChat.Types.RequestE2eeButton

        19 ->
            ModelTree.apply put AtChat.Types.AttachButton

        20 ->
            ModelTree.apply put AtChat.Types.CallButton

        21 ->
            ModelTree.apply put AtChat.Types.MicrophoneButton

        22 ->
            ModelTree.apply put AtChat.Types.EditInput

        23 ->
            ModelTree.apply put AtChat.Types.SaveEditButton

        24 ->
            ModelTree.apply put AtChat.Types.CancelEditButton

        _ ->
            ModelTree.apply put AtChat.Types.NewMessagesButton


tree_AtChat_UInt64_UInt16 put value =
    ModelTree.int put value


tree_AtChat_UInt64_UInt24 put value =
    ModelTree.int put value


tree_AtChat_UInt64_UInt64 put value =
    case value of
        AtChat.UInt64.UInt64 _ ->
            ModelTree.variant "UInt64" 1 (args_AtChat_UInt64_UInt64 put value) [] (ModelTree.unchanged put value)


args_AtChat_UInt64_UInt64 put value i =
    case value of
        AtChat.UInt64.UInt64 a0 ->
            ModelTree.tuple3 tree_AtChat_UInt64_UInt16 tree_AtChat_UInt64_UInt24 tree_AtChat_UInt64_UInt24 (ModelTree.Put (\new -> ModelTree.apply put (AtChat.UInt64.UInt64 new))) a0


tree_AtChat_Url_Protocol put value =
    case value of
        AtChat.Url.Http ->
            ModelTree.variant "Http" 0 ModelTree.noChild names_AtChat_Url_Protocol (choose_AtChat_Url_Protocol put)

        AtChat.Url.Https ->
            ModelTree.variant "Https" 0 ModelTree.noChild names_AtChat_Url_Protocol (choose_AtChat_Url_Protocol put)


names_AtChat_Url_Protocol =
    [ "Http"
    , "Https"
    ]


choose_AtChat_Url_Protocol put i =
    case i of
        0 ->
            ModelTree.apply put AtChat.Url.Http

        _ ->
            ModelTree.apply put AtChat.Url.Https


tree_AtChat_Url_Url put value =
    ModelTree.record [ "protocol", "host", "port_", "path", "query", "fragment" ] (field_AtChat_Url_Url put value)


field_AtChat_Url_Url put value i =
    case i of
        0 ->
            tree_AtChat_Url_Protocol (ModelTree.Put (\x -> ModelTree.apply put { value | protocol = x })) value.protocol

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | host = x })) value.host

        2 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | port_ = x })) value.port_

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | path = x })) value.path

        4 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | query = x })) value.query

        _ ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | fragment = x })) value.fragment


tree_AuditLog_Entry put value =
    ModelTree.record [ "id", "source", "text", "from", "to", "count", "bytes" ] (field_AuditLog_Entry put value)


field_AuditLog_Entry put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "AuditLog.EntryId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            tree_AuditLog_Source (ModelTree.Put (\x -> ModelTree.apply put { value | source = x })) value.source

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text

        3 ->
            ModelTree.maybe ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | from = x })) value.from

        4 ->
            ModelTree.maybe ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | to = x })) value.to

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | count = x })) value.count

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | bytes = x })) value.bytes


tree_AuditLog_Reader put value =
    ModelTree.record [ "words", "upTo", "before", "found", "state" ] (field_AuditLog_Reader put value)


field_AuditLog_Reader put value i =
    case i of
        0 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | words = x })) value.words

        1 ->
            ModelTree.maybe ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | upTo = x })) value.upTo

        2 ->
            ModelTree.maybe (ModelTree.opaqueTree "AuditLog.EntryId") (ModelTree.Put (\x -> ModelTree.apply put { value | before = x })) value.before

        3 ->
            ModelTree.list tree_AuditLog_Entry (ModelTree.Put (\x -> ModelTree.apply put { value | found = x })) value.found

        _ ->
            tree_AuditLog_ReaderState (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state


tree_AuditLog_ReaderState put value =
    case value of
        AuditLog.Reading ->
            ModelTree.variant "Reading" 0 ModelTree.noChild names_AuditLog_ReaderState (choose_AuditLog_ReaderState put)

        AuditLog.PageFull ->
            ModelTree.variant "PageFull" 0 ModelTree.noChild names_AuditLog_ReaderState (choose_AuditLog_ReaderState put)

        AuditLog.AtEnd ->
            ModelTree.variant "AtEnd" 0 ModelTree.noChild names_AuditLog_ReaderState (choose_AuditLog_ReaderState put)


names_AuditLog_ReaderState =
    [ "Reading"
    , "PageFull"
    , "AtEnd"
    ]


choose_AuditLog_ReaderState put i =
    case i of
        0 ->
            ModelTree.apply put AuditLog.Reading

        1 ->
            ModelTree.apply put AuditLog.PageFull

        _ ->
            ModelTree.apply put AuditLog.AtEnd


tree_AuditLog_Source put value =
    case value of
        AuditLog.User ->
            ModelTree.variant "User" 0 ModelTree.noChild names_AuditLog_Source (choose_AuditLog_Source put)

        AuditLog.Host ->
            ModelTree.variant "Host" 0 ModelTree.noChild names_AuditLog_Source (choose_AuditLog_Source put)

        AuditLog.Asked ->
            ModelTree.variant "Asked" 0 ModelTree.noChild names_AuditLog_Source (choose_AuditLog_Source put)


names_AuditLog_Source =
    [ "User"
    , "Host"
    , "Asked"
    ]


choose_AuditLog_Source put i =
    case i of
        0 ->
            ModelTree.apply put AuditLog.User

        1 ->
            ModelTree.apply put AuditLog.Host

        _ ->
            ModelTree.apply put AuditLog.Asked


tree_Blogs_Blog put value =
    ModelTree.record [ "title", "source" ] (field_Blogs_Blog put value)


field_Blogs_Blog put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        _ ->
            tree_Blogs_Types_Source (ModelTree.Put (\x -> ModelTree.apply put { value | source = x })) value.source


tree_Blogs_BlogState put value =
    ModelTree.record [ "number", "opened", "source", "title", "posts", "nextCursor", "state", "wanted", "fromSearch" ] (field_Blogs_BlogState put value)


field_Blogs_BlogState put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | opened = x })) value.opened

        2 ->
            tree_Blogs_Types_Source (ModelTree.Put (\x -> ModelTree.apply put { value | source = x })) value.source

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        4 ->
            ModelTree.list tree_Blogs_Types_Post (ModelTree.Put (\x -> ModelTree.apply put { value | posts = x })) value.posts

        5 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | nextCursor = x })) value.nextCursor

        6 ->
            tree_Blogs_ListState (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state

        7 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | wanted = x })) value.wanted

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | fromSearch = x })) value.fromSearch


tree_Blogs_BodyState put value =
    case value of
        Blogs.BodyLoading ->
            ModelTree.variant "BodyLoading" 0 (args_Blogs_BodyState put value) names_Blogs_BodyState (choose_Blogs_BodyState put)

        Blogs.BodyLoaded _ ->
            ModelTree.variant "BodyLoaded" 1 (args_Blogs_BodyState put value) names_Blogs_BodyState (choose_Blogs_BodyState put)

        Blogs.BodyFailed _ ->
            ModelTree.variant "BodyFailed" 1 (args_Blogs_BodyState put value) names_Blogs_BodyState (choose_Blogs_BodyState put)


args_Blogs_BodyState put value i =
    case value of
        Blogs.BodyLoading ->
            ModelTree.noChild i

        Blogs.BodyLoaded a0 ->
            tree_Blogs_Content (ModelTree.Put (\new -> ModelTree.apply put (Blogs.BodyLoaded new))) a0

        Blogs.BodyFailed a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Blogs.BodyFailed new))) a0


names_Blogs_BodyState =
    [ "BodyLoading"
    ]


choose_Blogs_BodyState put _ =
    ModelTree.apply put Blogs.BodyLoading


tree_Blogs_CommentsState put value =
    case value of
        Blogs.CommentsLoading ->
            ModelTree.variant "CommentsLoading" 0 (args_Blogs_CommentsState put value) names_Blogs_CommentsState (choose_Blogs_CommentsState put)

        Blogs.CommentsLoaded _ ->
            ModelTree.variant "CommentsLoaded" 1 (args_Blogs_CommentsState put value) names_Blogs_CommentsState (choose_Blogs_CommentsState put)

        Blogs.CommentsUnavailable _ ->
            ModelTree.variant "CommentsUnavailable" 1 (args_Blogs_CommentsState put value) names_Blogs_CommentsState (choose_Blogs_CommentsState put)


args_Blogs_CommentsState put value i =
    case value of
        Blogs.CommentsLoading ->
            ModelTree.noChild i

        Blogs.CommentsLoaded a0 ->
            ModelTree.list tree_Blogs_Types_Comment (ModelTree.Put (\new -> ModelTree.apply put (Blogs.CommentsLoaded new))) a0

        Blogs.CommentsUnavailable a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Blogs.CommentsUnavailable new))) a0


names_Blogs_CommentsState =
    [ "CommentsLoading"
    ]


choose_Blogs_CommentsState put _ =
    ModelTree.apply put Blogs.CommentsLoading


tree_Blogs_Content put value =
    ModelTree.record [ "blocks", "images" ] (field_Blogs_Content put value)


field_Blogs_Content put value i =
    case i of
        0 ->
            ModelTree.list tree_WebViewer_Types_Block (ModelTree.Put (\x -> ModelTree.apply put { value | blocks = x })) value.blocks

        _ ->
            ModelTree.array tree_WebViewer_PageImage (ModelTree.Put (\x -> ModelTree.apply put { value | images = x })) value.images


tree_Blogs_ListState put value =
    case value of
        Blogs.ListLoading ->
            ModelTree.variant "ListLoading" 0 (args_Blogs_ListState put value) names_Blogs_ListState (choose_Blogs_ListState put)

        Blogs.ListLoaded ->
            ModelTree.variant "ListLoaded" 0 (args_Blogs_ListState put value) names_Blogs_ListState (choose_Blogs_ListState put)

        Blogs.ListFailed _ ->
            ModelTree.variant "ListFailed" 1 (args_Blogs_ListState put value) names_Blogs_ListState (choose_Blogs_ListState put)


args_Blogs_ListState put value i =
    case value of
        Blogs.ListLoading ->
            ModelTree.noChild i

        Blogs.ListLoaded ->
            ModelTree.noChild i

        Blogs.ListFailed a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Blogs.ListFailed new))) a0


names_Blogs_ListState =
    [ "ListLoading"
    , "ListLoaded"
    ]


choose_Blogs_ListState put i =
    case i of
        0 ->
            ModelTree.apply put Blogs.ListLoading

        _ ->
            ModelTree.apply put Blogs.ListLoaded


tree_Blogs_Model put value =
    ModelTree.record [ "saved", "favorites", "search", "page", "blog", "post", "requestCount", "message" ] (field_Blogs_Model put value)


field_Blogs_Model put value i =
    case i of
        0 ->
            ModelTree.list tree_Blogs_Blog (ModelTree.Put (\x -> ModelTree.apply put { value | saved = x })) value.saved

        1 ->
            ModelTree.list tree_Blogs_Blog (ModelTree.Put (\x -> ModelTree.apply put { value | favorites = x })) value.favorites

        2 ->
            ModelTree.maybe tree_Blogs_SearchState (ModelTree.Put (\x -> ModelTree.apply put { value | search = x })) value.search

        3 ->
            tree_Blogs_Page (ModelTree.Put (\x -> ModelTree.apply put { value | page = x })) value.page

        4 ->
            ModelTree.maybe tree_Blogs_BlogState (ModelTree.Put (\x -> ModelTree.apply put { value | blog = x })) value.blog

        5 ->
            ModelTree.maybe tree_Blogs_PostState (ModelTree.Put (\x -> ModelTree.apply put { value | post = x })) value.post

        6 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | requestCount = x })) value.requestCount

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | message = x })) value.message


tree_Blogs_Page put value =
    case value of
        Blogs.BlogsPage ->
            ModelTree.variant "BlogsPage" 0 ModelTree.noChild names_Blogs_Page (choose_Blogs_Page put)

        Blogs.SearchPage ->
            ModelTree.variant "SearchPage" 0 ModelTree.noChild names_Blogs_Page (choose_Blogs_Page put)

        Blogs.PostsPage ->
            ModelTree.variant "PostsPage" 0 ModelTree.noChild names_Blogs_Page (choose_Blogs_Page put)

        Blogs.PostPage ->
            ModelTree.variant "PostPage" 0 ModelTree.noChild names_Blogs_Page (choose_Blogs_Page put)


names_Blogs_Page =
    [ "BlogsPage"
    , "SearchPage"
    , "PostsPage"
    , "PostPage"
    ]


choose_Blogs_Page put i =
    case i of
        0 ->
            ModelTree.apply put Blogs.BlogsPage

        1 ->
            ModelTree.apply put Blogs.SearchPage

        2 ->
            ModelTree.apply put Blogs.PostsPage

        _ ->
            ModelTree.apply put Blogs.PostPage


tree_Blogs_PostState put value =
    ModelTree.record [ "number", "source", "key", "post", "body", "comments" ] (field_Blogs_PostState put value)


field_Blogs_PostState put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        1 ->
            tree_Blogs_Types_Source (ModelTree.Put (\x -> ModelTree.apply put { value | source = x })) value.source

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | key = x })) value.key

        3 ->
            ModelTree.maybe tree_Blogs_Types_Post (ModelTree.Put (\x -> ModelTree.apply put { value | post = x })) value.post

        4 ->
            tree_Blogs_BodyState (ModelTree.Put (\x -> ModelTree.apply put { value | body = x })) value.body

        _ ->
            tree_Blogs_CommentsState (ModelTree.Put (\x -> ModelTree.apply put { value | comments = x })) value.comments


tree_Blogs_SearchPart put value =
    case value of
        Blogs.SearchLoading ->
            ModelTree.variant "SearchLoading" 0 (args_Blogs_SearchPart put value) names_Blogs_SearchPart (choose_Blogs_SearchPart put)

        Blogs.SearchLoaded _ ->
            ModelTree.variant "SearchLoaded" 1 (args_Blogs_SearchPart put value) names_Blogs_SearchPart (choose_Blogs_SearchPart put)

        Blogs.SearchFailed _ ->
            ModelTree.variant "SearchFailed" 1 (args_Blogs_SearchPart put value) names_Blogs_SearchPart (choose_Blogs_SearchPart put)


args_Blogs_SearchPart put value i =
    case value of
        Blogs.SearchLoading ->
            ModelTree.noChild i

        Blogs.SearchLoaded a0 ->
            ModelTree.list tree_Blogs_Types_Found (ModelTree.Put (\new -> ModelTree.apply put (Blogs.SearchLoaded new))) a0

        Blogs.SearchFailed a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Blogs.SearchFailed new))) a0


names_Blogs_SearchPart =
    [ "SearchLoading"
    ]


choose_Blogs_SearchPart put _ =
    ModelTree.apply put Blogs.SearchLoading


tree_Blogs_SearchState put value =
    ModelTree.record [ "number", "query", "substack", "medium" ] (field_Blogs_SearchState put value)


field_Blogs_SearchState put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | query = x })) value.query

        2 ->
            tree_Blogs_SearchPart (ModelTree.Put (\x -> ModelTree.apply put { value | substack = x })) value.substack

        _ ->
            tree_Blogs_SearchPart (ModelTree.Put (\x -> ModelTree.apply put { value | medium = x })) value.medium


tree_Blogs_Types_Comment put value =
    case value of
        Blogs.Types.Comment _ ->
            ModelTree.variant "Comment" 1 (args_Blogs_Types_Comment put value) [] (ModelTree.unchanged put value)


args_Blogs_Types_Comment put value i =
    case value of
        Blogs.Types.Comment a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "index", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | index = x1 })) value1.index ), ( "author", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | author = x1 })) value1.author ), ( "date", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | date = x1 })) value1.date ), ( "likes", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | likes = x1 })) value1.likes ), ( "content", \() -> ModelTree.list tree_WebViewer_Types_Span (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | content = x1 })) value1.content ), ( "children", \() -> ModelTree.list tree_Blogs_Types_Comment (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | children = x1 })) value1.children ), ( "descendants", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | descendants = x1 })) value1.descendants ), ( "isExpanded", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | isExpanded = x1 })) value1.isExpanded ), ( "indentsReplies", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | indentsReplies = x1 })) value1.indentsReplies ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Blogs.Types.Comment new))) a0


tree_Blogs_Types_Found put value =
    ModelTree.record [ "title", "source", "about" ] (field_Blogs_Types_Found put value)


field_Blogs_Types_Found put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        1 ->
            tree_Blogs_Types_Source (ModelTree.Put (\x -> ModelTree.apply put { value | source = x })) value.source

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | about = x })) value.about


tree_Blogs_Types_Post put value =
    ModelTree.record [ "id", "slug", "url", "title", "subtitle", "author", "date", "isPaid", "likes", "comments", "html" ] (field_Blogs_Types_Post put value)


field_Blogs_Types_Post put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Blogs.PostId.PostId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | slug = x })) value.slug

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | url = x })) value.url

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        4 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | subtitle = x })) value.subtitle

        5 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | author = x })) value.author

        6 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | date = x })) value.date

        7 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | isPaid = x })) value.isPaid

        8 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | likes = x })) value.likes

        9 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | comments = x })) value.comments

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | html = x })) value.html


tree_Blogs_Types_Site put value =
    case value of
        Blogs.Types.SubstackSite ->
            ModelTree.variant "SubstackSite" 0 ModelTree.noChild names_Blogs_Types_Site (choose_Blogs_Types_Site put)

        Blogs.Types.MediumSite ->
            ModelTree.variant "MediumSite" 0 ModelTree.noChild names_Blogs_Types_Site (choose_Blogs_Types_Site put)


names_Blogs_Types_Site =
    [ "SubstackSite"
    , "MediumSite"
    ]


choose_Blogs_Types_Site put i =
    case i of
        0 ->
            ModelTree.apply put Blogs.Types.SubstackSite

        _ ->
            ModelTree.apply put Blogs.Types.MediumSite


tree_Blogs_Types_Source put value =
    case value of
        Blogs.Types.Substack _ ->
            ModelTree.variant "Substack" 1 (args_Blogs_Types_Source put value) [] (ModelTree.unchanged put value)

        Blogs.Types.Feed _ ->
            ModelTree.variant "Feed" 1 (args_Blogs_Types_Source put value) [] (ModelTree.unchanged put value)


args_Blogs_Types_Source put value i =
    case value of
        Blogs.Types.Substack a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Blogs.Types.Substack new))) a0

        Blogs.Types.Feed a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Blogs.Types.Feed new))) a0


tree_Blogs_Types_UiId put value =
    case value of
        Blogs.Types.AddressInput ->
            ModelTree.variant "AddressInput" 0 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.GoButton ->
            ModelTree.variant "GoButton" 0 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.BlogsButton ->
            ModelTree.variant "BlogsButton" 0 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.PostsButton ->
            ModelTree.variant "PostsButton" 0 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.RefreshButton ->
            ModelTree.variant "RefreshButton" 0 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.MorePostsButton ->
            ModelTree.variant "MorePostsButton" 0 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.SavedBlogButton _ ->
            ModelTree.variant "SavedBlogButton" 1 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.RemoveBlogButton _ ->
            ModelTree.variant "RemoveBlogButton" 1 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.SavedFavoriteButton _ ->
            ModelTree.variant "SavedFavoriteButton" 1 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.FavoriteButton _ ->
            ModelTree.variant "FavoriteButton" 1 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.UnfavoriteButton _ ->
            ModelTree.variant "UnfavoriteButton" 1 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.ShownFavoriteButton ->
            ModelTree.variant "ShownFavoriteButton" 0 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.FoundButton _ _ ->
            ModelTree.variant "FoundButton" 2 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.FoundFavoriteButton _ _ ->
            ModelTree.variant "FoundFavoriteButton" 2 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.SearchButton ->
            ModelTree.variant "SearchButton" 0 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.PostButton _ ->
            ModelTree.variant "PostButton" 1 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.CommentToggle _ ->
            ModelTree.variant "CommentToggle" 1 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.Link ->
            ModelTree.variant "Link" 0 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.BlogsViewport ->
            ModelTree.variant "BlogsViewport" 0 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.SearchViewport _ ->
            ModelTree.variant "SearchViewport" 1 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.PostsViewport _ ->
            ModelTree.variant "PostsViewport" 1 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)

        Blogs.Types.PostViewport _ ->
            ModelTree.variant "PostViewport" 1 (args_Blogs_Types_UiId put value) names_Blogs_Types_UiId (choose_Blogs_Types_UiId put)


args_Blogs_Types_UiId put value i =
    case value of
        Blogs.Types.AddressInput ->
            ModelTree.noChild i

        Blogs.Types.GoButton ->
            ModelTree.noChild i

        Blogs.Types.BlogsButton ->
            ModelTree.noChild i

        Blogs.Types.PostsButton ->
            ModelTree.noChild i

        Blogs.Types.RefreshButton ->
            ModelTree.noChild i

        Blogs.Types.MorePostsButton ->
            ModelTree.noChild i

        Blogs.Types.SavedBlogButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Blogs.Types.SavedBlogButton new))) a0

        Blogs.Types.RemoveBlogButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Blogs.Types.RemoveBlogButton new))) a0

        Blogs.Types.SavedFavoriteButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Blogs.Types.SavedFavoriteButton new))) a0

        Blogs.Types.FavoriteButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Blogs.Types.FavoriteButton new))) a0

        Blogs.Types.UnfavoriteButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Blogs.Types.UnfavoriteButton new))) a0

        Blogs.Types.ShownFavoriteButton ->
            ModelTree.noChild i

        Blogs.Types.FoundButton a0 a1 ->
            case i of
                0 ->
                    tree_Blogs_Types_Site (ModelTree.Put (\new -> ModelTree.apply put (Blogs.Types.FoundButton new a1))) a0

                _ ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Blogs.Types.FoundButton a0 new))) a1

        Blogs.Types.FoundFavoriteButton a0 a1 ->
            case i of
                0 ->
                    tree_Blogs_Types_Site (ModelTree.Put (\new -> ModelTree.apply put (Blogs.Types.FoundFavoriteButton new a1))) a0

                _ ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Blogs.Types.FoundFavoriteButton a0 new))) a1

        Blogs.Types.SearchButton ->
            ModelTree.noChild i

        Blogs.Types.PostButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Blogs.Types.PostButton new))) a0

        Blogs.Types.CommentToggle a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Blogs.Types.CommentToggle new))) a0

        Blogs.Types.Link ->
            ModelTree.noChild i

        Blogs.Types.BlogsViewport ->
            ModelTree.noChild i

        Blogs.Types.SearchViewport a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Blogs.Types.SearchViewport new))) a0

        Blogs.Types.PostsViewport a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Blogs.Types.PostsViewport new))) a0

        Blogs.Types.PostViewport a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Blogs.Types.PostViewport new))) a0


names_Blogs_Types_UiId =
    [ "AddressInput"
    , "GoButton"
    , "BlogsButton"
    , "PostsButton"
    , "RefreshButton"
    , "MorePostsButton"
    , "ShownFavoriteButton"
    , "SearchButton"
    , "Link"
    , "BlogsViewport"
    ]


choose_Blogs_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Blogs.Types.AddressInput

        1 ->
            ModelTree.apply put Blogs.Types.GoButton

        2 ->
            ModelTree.apply put Blogs.Types.BlogsButton

        3 ->
            ModelTree.apply put Blogs.Types.PostsButton

        4 ->
            ModelTree.apply put Blogs.Types.RefreshButton

        5 ->
            ModelTree.apply put Blogs.Types.MorePostsButton

        6 ->
            ModelTree.apply put Blogs.Types.ShownFavoriteButton

        7 ->
            ModelTree.apply put Blogs.Types.SearchButton

        8 ->
            ModelTree.apply put Blogs.Types.Link

        _ ->
            ModelTree.apply put Blogs.Types.BlogsViewport


tree_Bluesky_Model put value =
    ModelTree.record [ "visit", "back", "forward", "pictures", "counter", "adultAllowed", "signedOutShown", "showOptions", "hideReposts" ] (field_Bluesky_Model put value)


field_Bluesky_Model put value i =
    case i of
        0 ->
            tree_Bluesky_Visit (ModelTree.Put (\x -> ModelTree.apply put { value | visit = x })) value.visit

        1 ->
            ModelTree.list tree_Bluesky_Visit (ModelTree.Put (\x -> ModelTree.apply put { value | back = x })) value.back

        2 ->
            ModelTree.list tree_Bluesky_Visit (ModelTree.Put (\x -> ModelTree.apply put { value | forward = x })) value.forward

        3 ->
            ModelTree.seqDict ModelTree.string tree_Bluesky_PictureEntry (ModelTree.Put (\x -> ModelTree.apply put { value | pictures = x })) value.pictures

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | counter = x })) value.counter

        5 ->
            ModelTree.seqDict (ModelTree.opaqueTree "Bluesky.Did.Did") ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | adultAllowed = x })) value.adultAllowed

        6 ->
            ModelTree.seqDict (ModelTree.opaqueTree "Bluesky.Did.Did") ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | signedOutShown = x })) value.signedOutShown

        7 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | showOptions = x })) value.showOptions

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | hideReposts = x })) value.hideReposts


tree_Bluesky_PictureEntry put value =
    ModelTree.record [ "number", "state" ] (field_Bluesky_PictureEntry put value)


field_Bluesky_PictureEntry put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        _ ->
            ModelTree.opaqueTree "Bluesky.PictureState" (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state


tree_Bluesky_Visit put value =
    ModelTree.record [ "number", "screen", "profile", "entries", "cursor", "waiting", "profileWaiting", "error" ] (field_Bluesky_Visit put value)


field_Bluesky_Visit put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        1 ->
            tree_Bluesky_Api_Screen (ModelTree.Put (\x -> ModelTree.apply put { value | screen = x })) value.screen

        2 ->
            ModelTree.maybe tree_Bluesky_Api_Profile (ModelTree.Put (\x -> ModelTree.apply put { value | profile = x })) value.profile

        3 ->
            ModelTree.list tree_Bluesky_Api_Entry (ModelTree.Put (\x -> ModelTree.apply put { value | entries = x })) value.entries

        4 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | cursor = x })) value.cursor

        5 ->
            ModelTree.opaqueTree "Bluesky.Waiting" (ModelTree.Put (\x -> ModelTree.apply put { value | waiting = x })) value.waiting

        6 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | profileWaiting = x })) value.profileWaiting

        _ ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | error = x })) value.error


tree_Bluesky_Api_Author put value =
    ModelTree.record [ "did", "handle", "name", "avatar", "signedInOnly", "sensitive" ] (field_Bluesky_Api_Author put value)


field_Bluesky_Api_Author put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Bluesky.Did.Did" (ModelTree.Put (\x -> ModelTree.apply put { value | did = x })) value.did

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | handle = x })) value.handle

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        3 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | avatar = x })) value.avatar

        4 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | signedInOnly = x })) value.signedInOnly

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | sensitive = x })) value.sensitive


tree_Bluesky_Api_Card put value =
    ModelTree.record [ "url", "title", "description", "thumb" ] (field_Bluesky_Api_Card put value)


field_Bluesky_Api_Card put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | url = x })) value.url

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | description = x })) value.description

        _ ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | thumb = x })) value.thumb


tree_Bluesky_Api_Entry put value =
    ModelTree.record [ "post", "repostedBy", "replyingTo", "depth", "focused" ] (field_Bluesky_Api_Entry put value)


field_Bluesky_Api_Entry put value i =
    case i of
        0 ->
            tree_Bluesky_Api_Post (ModelTree.Put (\x -> ModelTree.apply put { value | post = x })) value.post

        1 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | repostedBy = x })) value.repostedBy

        2 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | replyingTo = x })) value.replyingTo

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | depth = x })) value.depth

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | focused = x })) value.focused


tree_Bluesky_Api_Picture put value =
    ModelTree.record [ "url", "alt", "size" ] (field_Bluesky_Api_Picture put value)


field_Bluesky_Api_Picture put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | url = x })) value.url

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | alt = x })) value.alt

        _ ->
            ModelTree.maybe (ModelTree.tuple2 ModelTree.int ModelTree.int) (ModelTree.Put (\x -> ModelTree.apply put { value | size = x })) value.size


tree_Bluesky_Api_Post put value =
    ModelTree.record [ "uri", "author", "text", "date", "pictures", "card", "quote", "hasVideo", "replies", "reposts", "likes", "sensitive" ] (field_Bluesky_Api_Post put value)


field_Bluesky_Api_Post put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Bluesky.PostUri.PostUri" (ModelTree.Put (\x -> ModelTree.apply put { value | uri = x })) value.uri

        1 ->
            tree_Bluesky_Api_Author (ModelTree.Put (\x -> ModelTree.apply put { value | author = x })) value.author

        2 ->
            ModelTree.list tree_Bluesky_Api_Span (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text

        3 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | date = x })) value.date

        4 ->
            ModelTree.list tree_Bluesky_Api_Picture (ModelTree.Put (\x -> ModelTree.apply put { value | pictures = x })) value.pictures

        5 ->
            ModelTree.maybe tree_Bluesky_Api_Card (ModelTree.Put (\x -> ModelTree.apply put { value | card = x })) value.card

        6 ->
            ModelTree.maybe tree_Bluesky_Api_Quote (ModelTree.Put (\x -> ModelTree.apply put { value | quote = x })) value.quote

        7 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | hasVideo = x })) value.hasVideo

        8 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | replies = x })) value.replies

        9 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | reposts = x })) value.reposts

        10 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | likes = x })) value.likes

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | sensitive = x })) value.sensitive


tree_Bluesky_Api_Profile put value =
    ModelTree.record [ "author", "description", "followers", "follows", "posts" ] (field_Bluesky_Api_Profile put value)


field_Bluesky_Api_Profile put value i =
    case i of
        0 ->
            tree_Bluesky_Api_Author (ModelTree.Put (\x -> ModelTree.apply put { value | author = x })) value.author

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | description = x })) value.description

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | followers = x })) value.followers

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | follows = x })) value.follows

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | posts = x })) value.posts


tree_Bluesky_Api_Quote put value =
    case value of
        Bluesky.Api.Quoted _ ->
            ModelTree.variant "Quoted" 1 (args_Bluesky_Api_Quote put value) names_Bluesky_Api_Quote (choose_Bluesky_Api_Quote put)

        Bluesky.Api.QuoteUnavailable ->
            ModelTree.variant "QuoteUnavailable" 0 (args_Bluesky_Api_Quote put value) names_Bluesky_Api_Quote (choose_Bluesky_Api_Quote put)


args_Bluesky_Api_Quote put value i =
    case value of
        Bluesky.Api.Quoted a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "uri", \() -> ModelTree.opaqueTree "Bluesky.PostUri.PostUri" (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | uri = x1 })) value1.uri ), ( "author", \() -> tree_Bluesky_Api_Author (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | author = x1 })) value1.author ), ( "text", \() -> ModelTree.list tree_Bluesky_Api_Span (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | text = x1 })) value1.text ), ( "date", \() -> ModelTree.maybe ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | date = x1 })) value1.date ), ( "hasMore", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | hasMore = x1 })) value1.hasMore ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Bluesky.Api.Quoted new))) a0

        Bluesky.Api.QuoteUnavailable ->
            ModelTree.noChild i


names_Bluesky_Api_Quote =
    [ "QuoteUnavailable"
    ]


choose_Bluesky_Api_Quote put _ =
    ModelTree.apply put Bluesky.Api.QuoteUnavailable


tree_Bluesky_Api_Screen put value =
    case value of
        Bluesky.Api.PopularScreen ->
            ModelTree.variant "PopularScreen" 0 (args_Bluesky_Api_Screen put value) names_Bluesky_Api_Screen (choose_Bluesky_Api_Screen put)

        Bluesky.Api.ProfileScreen _ ->
            ModelTree.variant "ProfileScreen" 1 (args_Bluesky_Api_Screen put value) names_Bluesky_Api_Screen (choose_Bluesky_Api_Screen put)

        Bluesky.Api.ThreadScreen _ ->
            ModelTree.variant "ThreadScreen" 1 (args_Bluesky_Api_Screen put value) names_Bluesky_Api_Screen (choose_Bluesky_Api_Screen put)


args_Bluesky_Api_Screen put value i =
    case value of
        Bluesky.Api.PopularScreen ->
            ModelTree.noChild i

        Bluesky.Api.ProfileScreen a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Bluesky.Api.ProfileScreen new))) a0

        Bluesky.Api.ThreadScreen a0 ->
            ModelTree.opaqueTree "Bluesky.PostUri.PostUri" (ModelTree.Put (\new -> ModelTree.apply put (Bluesky.Api.ThreadScreen new))) a0


names_Bluesky_Api_Screen =
    [ "PopularScreen"
    ]


choose_Bluesky_Api_Screen put _ =
    ModelTree.apply put Bluesky.Api.PopularScreen


tree_Bluesky_Api_Span put value =
    ModelTree.record [ "text", "link" ] (field_Bluesky_Api_Span put value)


field_Bluesky_Api_Span put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text

        _ ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | link = x })) value.link


tree_Bluesky_Types_UiId put value =
    case value of
        Bluesky.Types.HandleInput ->
            ModelTree.variant "HandleInput" 0 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.GoButton ->
            ModelTree.variant "GoButton" 0 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.BackButton ->
            ModelTree.variant "BackButton" 0 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.ForwardButton ->
            ModelTree.variant "ForwardButton" 0 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.HideRepostsButton ->
            ModelTree.variant "HideRepostsButton" 0 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.PopularButton ->
            ModelTree.variant "PopularButton" 0 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.RefreshButton ->
            ModelTree.variant "RefreshButton" 0 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.MoreButton ->
            ModelTree.variant "MoreButton" 0 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.PostsViewport _ ->
            ModelTree.variant "PostsViewport" 1 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.AuthorButton _ ->
            ModelTree.variant "AuthorButton" 1 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.ThreadButton _ ->
            ModelTree.variant "ThreadButton" 1 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.QuoteButton _ ->
            ModelTree.variant "QuoteButton" 1 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.OptionsButton ->
            ModelTree.variant "OptionsButton" 0 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.OptionsViewport ->
            ModelTree.variant "OptionsViewport" 0 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.AllowAdultButton _ ->
            ModelTree.variant "AllowAdultButton" 1 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.ShowAccountButton _ ->
            ModelTree.variant "ShowAccountButton" 1 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.ShowQuotedButton _ ->
            ModelTree.variant "ShowQuotedButton" 1 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.ProfileAllowAdultButton ->
            ModelTree.variant "ProfileAllowAdultButton" 0 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.ProfileShowButton ->
            ModelTree.variant "ProfileShowButton" 0 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.RemoveAdultButton _ ->
            ModelTree.variant "RemoveAdultButton" 1 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.RemoveShownButton _ ->
            ModelTree.variant "RemoveShownButton" 1 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)

        Bluesky.Types.PostLink ->
            ModelTree.variant "PostLink" 0 (args_Bluesky_Types_UiId put value) names_Bluesky_Types_UiId (choose_Bluesky_Types_UiId put)


args_Bluesky_Types_UiId put value i =
    case value of
        Bluesky.Types.HandleInput ->
            ModelTree.noChild i

        Bluesky.Types.GoButton ->
            ModelTree.noChild i

        Bluesky.Types.BackButton ->
            ModelTree.noChild i

        Bluesky.Types.ForwardButton ->
            ModelTree.noChild i

        Bluesky.Types.HideRepostsButton ->
            ModelTree.noChild i

        Bluesky.Types.PopularButton ->
            ModelTree.noChild i

        Bluesky.Types.RefreshButton ->
            ModelTree.noChild i

        Bluesky.Types.MoreButton ->
            ModelTree.noChild i

        Bluesky.Types.PostsViewport a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Bluesky.Types.PostsViewport new))) a0

        Bluesky.Types.AuthorButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Bluesky.Types.AuthorButton new))) a0

        Bluesky.Types.ThreadButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Bluesky.Types.ThreadButton new))) a0

        Bluesky.Types.QuoteButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Bluesky.Types.QuoteButton new))) a0

        Bluesky.Types.OptionsButton ->
            ModelTree.noChild i

        Bluesky.Types.OptionsViewport ->
            ModelTree.noChild i

        Bluesky.Types.AllowAdultButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Bluesky.Types.AllowAdultButton new))) a0

        Bluesky.Types.ShowAccountButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Bluesky.Types.ShowAccountButton new))) a0

        Bluesky.Types.ShowQuotedButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Bluesky.Types.ShowQuotedButton new))) a0

        Bluesky.Types.ProfileAllowAdultButton ->
            ModelTree.noChild i

        Bluesky.Types.ProfileShowButton ->
            ModelTree.noChild i

        Bluesky.Types.RemoveAdultButton a0 ->
            ModelTree.opaqueTree "Bluesky.Did.Did" (ModelTree.Put (\new -> ModelTree.apply put (Bluesky.Types.RemoveAdultButton new))) a0

        Bluesky.Types.RemoveShownButton a0 ->
            ModelTree.opaqueTree "Bluesky.Did.Did" (ModelTree.Put (\new -> ModelTree.apply put (Bluesky.Types.RemoveShownButton new))) a0

        Bluesky.Types.PostLink ->
            ModelTree.noChild i


names_Bluesky_Types_UiId =
    [ "HandleInput"
    , "GoButton"
    , "BackButton"
    , "ForwardButton"
    , "HideRepostsButton"
    , "PopularButton"
    , "RefreshButton"
    , "MoreButton"
    , "OptionsButton"
    , "OptionsViewport"
    , "ProfileAllowAdultButton"
    , "ProfileShowButton"
    , "PostLink"
    ]


choose_Bluesky_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Bluesky.Types.HandleInput

        1 ->
            ModelTree.apply put Bluesky.Types.GoButton

        2 ->
            ModelTree.apply put Bluesky.Types.BackButton

        3 ->
            ModelTree.apply put Bluesky.Types.ForwardButton

        4 ->
            ModelTree.apply put Bluesky.Types.HideRepostsButton

        5 ->
            ModelTree.apply put Bluesky.Types.PopularButton

        6 ->
            ModelTree.apply put Bluesky.Types.RefreshButton

        7 ->
            ModelTree.apply put Bluesky.Types.MoreButton

        8 ->
            ModelTree.apply put Bluesky.Types.OptionsButton

        9 ->
            ModelTree.apply put Bluesky.Types.OptionsViewport

        10 ->
            ModelTree.apply put Bluesky.Types.ProfileAllowAdultButton

        11 ->
            ModelTree.apply put Bluesky.Types.ProfileShowButton

        _ ->
            ModelTree.apply put Bluesky.Types.PostLink


tree_BootInfo_Battery put value =
    ModelTree.record [ "batteries", "percent", "status" ] (field_BootInfo_Battery put value)


field_BootInfo_Battery put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | batteries = x })) value.batteries

        1 ->
            ModelTree.maybe ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | percent = x })) value.percent

        _ ->
            tree_BootInfo_BatteryStatus (ModelTree.Put (\x -> ModelTree.apply put { value | status = x })) value.status


tree_BootInfo_BatteryStatus put value =
    case value of
        BootInfo.Charging _ ->
            ModelTree.variant "Charging" 1 (args_BootInfo_BatteryStatus put value) names_BootInfo_BatteryStatus (choose_BootInfo_BatteryStatus put)

        BootInfo.FullyCharged ->
            ModelTree.variant "FullyCharged" 0 (args_BootInfo_BatteryStatus put value) names_BootInfo_BatteryStatus (choose_BootInfo_BatteryStatus put)

        BootInfo.Discharging _ ->
            ModelTree.variant "Discharging" 1 (args_BootInfo_BatteryStatus put value) names_BootInfo_BatteryStatus (choose_BootInfo_BatteryStatus put)

        BootInfo.BatteryStatusUnknown ->
            ModelTree.variant "BatteryStatusUnknown" 0 (args_BootInfo_BatteryStatus put value) names_BootInfo_BatteryStatus (choose_BootInfo_BatteryStatus put)


args_BootInfo_BatteryStatus put value i =
    case value of
        BootInfo.Charging a0 ->
            ModelTree.maybe (ModelTree.quantity ModelTree.float) (ModelTree.Put (\new -> ModelTree.apply put (BootInfo.Charging new))) a0

        BootInfo.FullyCharged ->
            ModelTree.noChild i

        BootInfo.Discharging a0 ->
            ModelTree.maybe (ModelTree.quantity ModelTree.float) (ModelTree.Put (\new -> ModelTree.apply put (BootInfo.Discharging new))) a0

        BootInfo.BatteryStatusUnknown ->
            ModelTree.noChild i


names_BootInfo_BatteryStatus =
    [ "FullyCharged"
    , "BatteryStatusUnknown"
    ]


choose_BootInfo_BatteryStatus put i =
    case i of
        0 ->
            ModelTree.apply put BootInfo.FullyCharged

        _ ->
            ModelTree.apply put BootInfo.BatteryStatusUnknown


tree_BootInfo_BootTimes put value =
    ModelTree.record [ "initMs", "elmMs", "frameMs" ] (field_BootInfo_BootTimes put value)


field_BootInfo_BootTimes put value i =
    case i of
        0 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | initMs = x })) value.initMs

        1 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | elmMs = x })) value.elmMs

        _ ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | frameMs = x })) value.frameMs


tree_BootInfo_Clock put value =
    ModelTree.record [ "minMhz", "maxMhz", "limitMhz", "governor", "hint" ] (field_BootInfo_Clock put value)


field_BootInfo_Clock put value i =
    case i of
        0 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | minMhz = x })) value.minMhz

        1 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | maxMhz = x })) value.maxMhz

        2 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | limitMhz = x })) value.limitMhz

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | governor = x })) value.governor

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | hint = x })) value.hint


tree_BootInfo_Model put value =
    ModelTree.record [ "image", "seconds", "gptDisks", "battery", "cpufreqPolicies", "clock", "boot", "firmwareMs" ] (field_BootInfo_Model put value)


field_BootInfo_Model put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "BootInfo.Image" (ModelTree.Put (\x -> ModelTree.apply put { value | image = x })) value.image

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | seconds = x })) value.seconds

        2 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | gptDisks = x })) value.gptDisks

        3 ->
            ModelTree.maybe tree_BootInfo_Battery (ModelTree.Put (\x -> ModelTree.apply put { value | battery = x })) value.battery

        4 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | cpufreqPolicies = x })) value.cpufreqPolicies

        5 ->
            ModelTree.maybe tree_BootInfo_Clock (ModelTree.Put (\x -> ModelTree.apply put { value | clock = x })) value.clock

        6 ->
            ModelTree.maybe tree_BootInfo_BootTimes (ModelTree.Put (\x -> ModelTree.apply put { value | boot = x })) value.boot

        _ ->
            ModelTree.maybe ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | firmwareMs = x })) value.firmwareMs


tree_Brightness_Backlight put value =
    ModelTree.record [ "path", "max" ] (field_Brightness_Backlight put value)


field_Brightness_Backlight put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | path = x })) value.path

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | max = x })) value.max


tree_Brightness_Model put value =
    ModelTree.record [ "backlight", "level", "lastAdjusted" ] (field_Brightness_Model put value)


field_Brightness_Model put value i =
    case i of
        0 ->
            ModelTree.maybe tree_Brightness_Backlight (ModelTree.Put (\x -> ModelTree.apply put { value | backlight = x })) value.backlight

        1 ->
            ModelTree.maybe ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | level = x })) value.level

        _ ->
            ModelTree.maybe ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | lastAdjusted = x })) value.lastAdjusted


tree_Calculator_Entry put value =
    case value of
        Calculator.Typed _ ->
            ModelTree.variant "Typed" 1 (args_Calculator_Entry put value) names_Calculator_Entry (choose_Calculator_Entry put)

        Calculator.Shown _ ->
            ModelTree.variant "Shown" 1 (args_Calculator_Entry put value) names_Calculator_Entry (choose_Calculator_Entry put)

        Calculator.Error ->
            ModelTree.variant "Error" 0 (args_Calculator_Entry put value) names_Calculator_Entry (choose_Calculator_Entry put)


args_Calculator_Entry put value i =
    case value of
        Calculator.Typed a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Calculator.Typed new))) a0

        Calculator.Shown a0 ->
            ModelTree.float (ModelTree.Put (\new -> ModelTree.apply put (Calculator.Shown new))) a0

        Calculator.Error ->
            ModelTree.noChild i


names_Calculator_Entry =
    [ "Error"
    ]


choose_Calculator_Entry put _ =
    ModelTree.apply put Calculator.Error


tree_Calculator_Model put value =
    ModelTree.record [ "entry", "pending", "repeat" ] (field_Calculator_Model put value)


field_Calculator_Model put value i =
    case i of
        0 ->
            tree_Calculator_Entry (ModelTree.Put (\x -> ModelTree.apply put { value | entry = x })) value.entry

        1 ->
            ModelTree.maybe (ModelTree.tuple2 ModelTree.float tree_Calculator_Types_Operator) (ModelTree.Put (\x -> ModelTree.apply put { value | pending = x })) value.pending

        _ ->
            ModelTree.maybe (ModelTree.tuple2 tree_Calculator_Types_Operator ModelTree.float) (ModelTree.Put (\x -> ModelTree.apply put { value | repeat = x })) value.repeat


tree_Calculator_Types_Key put value =
    case value of
        Calculator.Types.Digit _ ->
            ModelTree.variant "Digit" 1 (args_Calculator_Types_Key put value) names_Calculator_Types_Key (choose_Calculator_Types_Key put)

        Calculator.Types.Point ->
            ModelTree.variant "Point" 0 (args_Calculator_Types_Key put value) names_Calculator_Types_Key (choose_Calculator_Types_Key put)

        Calculator.Types.Operator _ ->
            ModelTree.variant "Operator" 1 (args_Calculator_Types_Key put value) names_Calculator_Types_Key (choose_Calculator_Types_Key put)

        Calculator.Types.Equals ->
            ModelTree.variant "Equals" 0 (args_Calculator_Types_Key put value) names_Calculator_Types_Key (choose_Calculator_Types_Key put)

        Calculator.Types.Negate ->
            ModelTree.variant "Negate" 0 (args_Calculator_Types_Key put value) names_Calculator_Types_Key (choose_Calculator_Types_Key put)

        Calculator.Types.Backspace ->
            ModelTree.variant "Backspace" 0 (args_Calculator_Types_Key put value) names_Calculator_Types_Key (choose_Calculator_Types_Key put)

        Calculator.Types.Clear ->
            ModelTree.variant "Clear" 0 (args_Calculator_Types_Key put value) names_Calculator_Types_Key (choose_Calculator_Types_Key put)


args_Calculator_Types_Key put value i =
    case value of
        Calculator.Types.Digit a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Calculator.Types.Digit new))) a0

        Calculator.Types.Point ->
            ModelTree.noChild i

        Calculator.Types.Operator a0 ->
            tree_Calculator_Types_Operator (ModelTree.Put (\new -> ModelTree.apply put (Calculator.Types.Operator new))) a0

        Calculator.Types.Equals ->
            ModelTree.noChild i

        Calculator.Types.Negate ->
            ModelTree.noChild i

        Calculator.Types.Backspace ->
            ModelTree.noChild i

        Calculator.Types.Clear ->
            ModelTree.noChild i


names_Calculator_Types_Key =
    [ "Point"
    , "Equals"
    , "Negate"
    , "Backspace"
    , "Clear"
    ]


choose_Calculator_Types_Key put i =
    case i of
        0 ->
            ModelTree.apply put Calculator.Types.Point

        1 ->
            ModelTree.apply put Calculator.Types.Equals

        2 ->
            ModelTree.apply put Calculator.Types.Negate

        3 ->
            ModelTree.apply put Calculator.Types.Backspace

        _ ->
            ModelTree.apply put Calculator.Types.Clear


tree_Calculator_Types_Operator put value =
    case value of
        Calculator.Types.Add ->
            ModelTree.variant "Add" 0 ModelTree.noChild names_Calculator_Types_Operator (choose_Calculator_Types_Operator put)

        Calculator.Types.Subtract ->
            ModelTree.variant "Subtract" 0 ModelTree.noChild names_Calculator_Types_Operator (choose_Calculator_Types_Operator put)

        Calculator.Types.Multiply ->
            ModelTree.variant "Multiply" 0 ModelTree.noChild names_Calculator_Types_Operator (choose_Calculator_Types_Operator put)

        Calculator.Types.Divide ->
            ModelTree.variant "Divide" 0 ModelTree.noChild names_Calculator_Types_Operator (choose_Calculator_Types_Operator put)


names_Calculator_Types_Operator =
    [ "Add"
    , "Subtract"
    , "Multiply"
    , "Divide"
    ]


choose_Calculator_Types_Operator put i =
    case i of
        0 ->
            ModelTree.apply put Calculator.Types.Add

        1 ->
            ModelTree.apply put Calculator.Types.Subtract

        2 ->
            ModelTree.apply put Calculator.Types.Multiply

        _ ->
            ModelTree.apply put Calculator.Types.Divide


tree_Calculator_Types_UiId put value =
    case value of
        Calculator.Types.KeyButton _ ->
            ModelTree.variant "KeyButton" 1 (args_Calculator_Types_UiId put value) [] (ModelTree.unchanged put value)


args_Calculator_Types_UiId put value i =
    case value of
        Calculator.Types.KeyButton a0 ->
            tree_Calculator_Types_Key (ModelTree.Put (\new -> ModelTree.apply put (Calculator.Types.KeyButton new))) a0


tree_Calendar_Link put value =
    ModelTree.record [ "id", "url", "calendar", "problem" ] (field_Calendar_Link put value)


field_Calendar_Link put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Calendar.LinkId.LinkId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | url = x })) value.url

        2 ->
            ModelTree.maybe tree_Calendar_ICal_Calendar (ModelTree.Put (\x -> ModelTree.apply put { value | calendar = x })) value.calendar

        _ ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | problem = x })) value.problem


tree_Calendar_Model put value =
    ModelTree.record [ "selected", "events", "typedEvent", "links", "nextLinkId", "typedLink", "linkProblem", "reminded", "remindersChecked", "fetched" ] (field_Calendar_Model put value)


field_Calendar_Model put value i =
    case i of
        0 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | selected = x })) value.selected

        1 ->
            ModelTree.dict ModelTree.int (ModelTree.list ModelTree.string) (ModelTree.Put (\x -> ModelTree.apply put { value | events = x })) value.events

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | typedEvent = x })) value.typedEvent

        3 ->
            ModelTree.list tree_Calendar_Link (ModelTree.Put (\x -> ModelTree.apply put { value | links = x })) value.links

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | nextLinkId = x })) value.nextLinkId

        5 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | typedLink = x })) value.typedLink

        6 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | linkProblem = x })) value.linkProblem

        7 ->
            ModelTree.set (ModelTree.tuple2 ModelTree.int ModelTree.string) (ModelTree.Put (\x -> ModelTree.apply put { value | reminded = x })) value.reminded

        8 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | remindersChecked = x })) value.remindersChecked

        _ ->
            ModelTree.maybe ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | fetched = x })) value.fetched


tree_Calendar_ICal_Calendar put value =
    ModelTree.record [ "name", "events" ] (field_Calendar_ICal_Calendar put value)


field_Calendar_ICal_Calendar put value i =
    case i of
        0 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        _ ->
            ModelTree.list tree_Calendar_ICal_Event (ModelTree.Put (\x -> ModelTree.apply put { value | events = x })) value.events


tree_Calendar_ICal_Event put value =
    ModelTree.record [ "summary", "start", "duration", "allDay", "zone", "repeat", "excluded" ] (field_Calendar_ICal_Event put value)


field_Calendar_ICal_Event put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | summary = x })) value.summary

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | start = x })) value.start

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | duration = x })) value.duration

        3 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | allDay = x })) value.allDay

        4 ->
            ModelTree.maybe tree_Calendar_Zone_Zone (ModelTree.Put (\x -> ModelTree.apply put { value | zone = x })) value.zone

        5 ->
            ModelTree.maybe tree_Calendar_ICal_Repeat (ModelTree.Put (\x -> ModelTree.apply put { value | repeat = x })) value.repeat

        _ ->
            ModelTree.list ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | excluded = x })) value.excluded


tree_Calendar_ICal_Frequency put value =
    case value of
        Calendar.ICal.Daily ->
            ModelTree.variant "Daily" 0 ModelTree.noChild names_Calendar_ICal_Frequency (choose_Calendar_ICal_Frequency put)

        Calendar.ICal.Weekly ->
            ModelTree.variant "Weekly" 0 ModelTree.noChild names_Calendar_ICal_Frequency (choose_Calendar_ICal_Frequency put)

        Calendar.ICal.Monthly ->
            ModelTree.variant "Monthly" 0 ModelTree.noChild names_Calendar_ICal_Frequency (choose_Calendar_ICal_Frequency put)

        Calendar.ICal.Yearly ->
            ModelTree.variant "Yearly" 0 ModelTree.noChild names_Calendar_ICal_Frequency (choose_Calendar_ICal_Frequency put)


names_Calendar_ICal_Frequency =
    [ "Daily"
    , "Weekly"
    , "Monthly"
    , "Yearly"
    ]


choose_Calendar_ICal_Frequency put i =
    case i of
        0 ->
            ModelTree.apply put Calendar.ICal.Daily

        1 ->
            ModelTree.apply put Calendar.ICal.Weekly

        2 ->
            ModelTree.apply put Calendar.ICal.Monthly

        _ ->
            ModelTree.apply put Calendar.ICal.Yearly


tree_Calendar_ICal_Repeat put value =
    ModelTree.record [ "frequency", "interval", "until", "byDay", "byMonthDay", "byMonth", "bySetPosition", "weekStart" ] (field_Calendar_ICal_Repeat put value)


field_Calendar_ICal_Repeat put value i =
    case i of
        0 ->
            tree_Calendar_ICal_Frequency (ModelTree.Put (\x -> ModelTree.apply put { value | frequency = x })) value.frequency

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | interval = x })) value.interval

        2 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | until = x })) value.until

        3 ->
            ModelTree.list (ModelTree.tuple2 ModelTree.int ModelTree.int) (ModelTree.Put (\x -> ModelTree.apply put { value | byDay = x })) value.byDay

        4 ->
            ModelTree.list ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | byMonthDay = x })) value.byMonthDay

        5 ->
            ModelTree.list ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | byMonth = x })) value.byMonth

        6 ->
            ModelTree.list ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | bySetPosition = x })) value.bySetPosition

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | weekStart = x })) value.weekStart


tree_Calendar_Types_UiId put value =
    case value of
        Calendar.Types.PreviousMonthButton ->
            ModelTree.variant "PreviousMonthButton" 0 (args_Calendar_Types_UiId put value) names_Calendar_Types_UiId (choose_Calendar_Types_UiId put)

        Calendar.Types.NextMonthButton ->
            ModelTree.variant "NextMonthButton" 0 (args_Calendar_Types_UiId put value) names_Calendar_Types_UiId (choose_Calendar_Types_UiId put)

        Calendar.Types.TodayButton ->
            ModelTree.variant "TodayButton" 0 (args_Calendar_Types_UiId put value) names_Calendar_Types_UiId (choose_Calendar_Types_UiId put)

        Calendar.Types.DayButton _ ->
            ModelTree.variant "DayButton" 1 (args_Calendar_Types_UiId put value) names_Calendar_Types_UiId (choose_Calendar_Types_UiId put)

        Calendar.Types.EventInput ->
            ModelTree.variant "EventInput" 0 (args_Calendar_Types_UiId put value) names_Calendar_Types_UiId (choose_Calendar_Types_UiId put)

        Calendar.Types.AddEventButton ->
            ModelTree.variant "AddEventButton" 0 (args_Calendar_Types_UiId put value) names_Calendar_Types_UiId (choose_Calendar_Types_UiId put)

        Calendar.Types.DeleteEventButton _ ->
            ModelTree.variant "DeleteEventButton" 1 (args_Calendar_Types_UiId put value) names_Calendar_Types_UiId (choose_Calendar_Types_UiId put)

        Calendar.Types.EventsViewport ->
            ModelTree.variant "EventsViewport" 0 (args_Calendar_Types_UiId put value) names_Calendar_Types_UiId (choose_Calendar_Types_UiId put)

        Calendar.Types.LinkInput ->
            ModelTree.variant "LinkInput" 0 (args_Calendar_Types_UiId put value) names_Calendar_Types_UiId (choose_Calendar_Types_UiId put)

        Calendar.Types.AddLinkButton ->
            ModelTree.variant "AddLinkButton" 0 (args_Calendar_Types_UiId put value) names_Calendar_Types_UiId (choose_Calendar_Types_UiId put)

        Calendar.Types.RemoveLinkButton _ ->
            ModelTree.variant "RemoveLinkButton" 1 (args_Calendar_Types_UiId put value) names_Calendar_Types_UiId (choose_Calendar_Types_UiId put)

        Calendar.Types.LinksViewport ->
            ModelTree.variant "LinksViewport" 0 (args_Calendar_Types_UiId put value) names_Calendar_Types_UiId (choose_Calendar_Types_UiId put)


args_Calendar_Types_UiId put value i =
    case value of
        Calendar.Types.PreviousMonthButton ->
            ModelTree.noChild i

        Calendar.Types.NextMonthButton ->
            ModelTree.noChild i

        Calendar.Types.TodayButton ->
            ModelTree.noChild i

        Calendar.Types.DayButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Calendar.Types.DayButton new))) a0

        Calendar.Types.EventInput ->
            ModelTree.noChild i

        Calendar.Types.AddEventButton ->
            ModelTree.noChild i

        Calendar.Types.DeleteEventButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Calendar.Types.DeleteEventButton new))) a0

        Calendar.Types.EventsViewport ->
            ModelTree.noChild i

        Calendar.Types.LinkInput ->
            ModelTree.noChild i

        Calendar.Types.AddLinkButton ->
            ModelTree.noChild i

        Calendar.Types.RemoveLinkButton a0 ->
            ModelTree.opaqueTree "Calendar.LinkId.LinkId" (ModelTree.Put (\new -> ModelTree.apply put (Calendar.Types.RemoveLinkButton new))) a0

        Calendar.Types.LinksViewport ->
            ModelTree.noChild i


names_Calendar_Types_UiId =
    [ "PreviousMonthButton"
    , "NextMonthButton"
    , "TodayButton"
    , "EventInput"
    , "AddEventButton"
    , "EventsViewport"
    , "LinkInput"
    , "AddLinkButton"
    , "LinksViewport"
    ]


choose_Calendar_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Calendar.Types.PreviousMonthButton

        1 ->
            ModelTree.apply put Calendar.Types.NextMonthButton

        2 ->
            ModelTree.apply put Calendar.Types.TodayButton

        3 ->
            ModelTree.apply put Calendar.Types.EventInput

        4 ->
            ModelTree.apply put Calendar.Types.AddEventButton

        5 ->
            ModelTree.apply put Calendar.Types.EventsViewport

        6 ->
            ModelTree.apply put Calendar.Types.LinkInput

        7 ->
            ModelTree.apply put Calendar.Types.AddLinkButton

        _ ->
            ModelTree.apply put Calendar.Types.LinksViewport


tree_Calendar_Zone_Change put value =
    ModelTree.record [ "month", "week", "weekday", "minutes" ] (field_Calendar_Zone_Change put value)


field_Calendar_Zone_Change put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | month = x })) value.month

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | week = x })) value.week

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | weekday = x })) value.weekday

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | minutes = x })) value.minutes


tree_Calendar_Zone_Zone put value =
    case value of
        Calendar.Zone.Fixed _ ->
            ModelTree.variant "Fixed" 1 (args_Calendar_Zone_Zone put value) [] (ModelTree.unchanged put value)

        Calendar.Zone.Daylight _ ->
            ModelTree.variant "Daylight" 1 (args_Calendar_Zone_Zone put value) [] (ModelTree.unchanged put value)


args_Calendar_Zone_Zone put value i =
    case value of
        Calendar.Zone.Fixed a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Calendar.Zone.Fixed new))) a0

        Calendar.Zone.Daylight a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "standard", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | standard = x1 })) value1.standard ), ( "daylight", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | daylight = x1 })) value1.daylight ), ( "start", \() -> tree_Calendar_Zone_Change (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | start = x1 })) value1.start ), ( "end", \() -> tree_Calendar_Zone_Change (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | end = x1 })) value1.end ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Calendar.Zone.Daylight new))) a0


tree_Chess_Connection put value =
    ModelTree.record [ "id", "request", "response", "heardAt" ] (field_Chess_Connection put value)


field_Chess_Connection put value i =
    case i of
        0 ->
            tree_Effect_TlsId (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | request = x })) value.request

        2 ->
            tree_Chess_Stream_Stream (ModelTree.Put (\x -> ModelTree.apply put { value | response = x })) value.response

        _ ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | heardAt = x })) value.heardAt


tree_Chess_Game put value =
    ModelTree.record [ "id", "connection", "full", "state", "stateAt", "position", "plays", "selected", "promoting", "sounds", "pending", "premove", "gone", "confirmResign" ] (field_Chess_Game put value)


field_Chess_Game put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Chess.GameId.GameId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.maybe tree_Chess_Connection (ModelTree.Put (\x -> ModelTree.apply put { value | connection = x })) value.connection

        2 ->
            ModelTree.maybe tree_Chess_Api_GameFull (ModelTree.Put (\x -> ModelTree.apply put { value | full = x })) value.full

        3 ->
            ModelTree.maybe tree_Chess_Api_GameState (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | stateAt = x })) value.stateAt

        5 ->
            tree_Chess_Rules_Position (ModelTree.Put (\x -> ModelTree.apply put { value | position = x })) value.position

        6 ->
            ModelTree.list tree_Chess_History_Play (ModelTree.Put (\x -> ModelTree.apply put { value | plays = x })) value.plays

        7 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | selected = x })) value.selected

        8 ->
            ModelTree.maybe (\put1 value1 -> ModelTree.fields [ ( "from", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | from = x1 })) value1.from ), ( "to", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | to = x1 })) value1.to ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | promoting = x })) value.promoting

        9 ->
            tree_Chess_Sounds_Model (ModelTree.Put (\x -> ModelTree.apply put { value | sounds = x })) value.sounds

        10 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | pending = x })) value.pending

        11 ->
            ModelTree.maybe tree_Chess_Rules_Move (ModelTree.Put (\x -> ModelTree.apply put { value | premove = x })) value.premove

        12 ->
            ModelTree.maybe (\put1 value1 -> ModelTree.fields [ ( "at", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | at = x1 })) value1.at ), ( "claimAfter", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | claimAfter = x1 })) value1.claimAfter ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | gone = x })) value.gone

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | confirmResign = x })) value.confirmResign


tree_Chess_Model put value =
    ModelTree.record [ "token", "tokenTyped", "account", "loggingIn", "challengeName", "timeControl", "rated", "games", "challenges", "events", "waiting", "expecting", "game", "computer", "drag", "browsing", "error", "connectionCount", "retryAt" ] (field_Chess_Model put value)


field_Chess_Model put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | token = x })) value.token

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | tokenTyped = x })) value.tokenTyped

        2 ->
            ModelTree.maybe tree_Chess_Api_Account (ModelTree.Put (\x -> ModelTree.apply put { value | account = x })) value.account

        3 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | loggingIn = x })) value.loggingIn

        4 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | challengeName = x })) value.challengeName

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | timeControl = x })) value.timeControl

        6 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | rated = x })) value.rated

        7 ->
            ModelTree.list tree_Chess_Api_GameSummary (ModelTree.Put (\x -> ModelTree.apply put { value | games = x })) value.games

        8 ->
            ModelTree.list tree_Chess_Api_Challenge (ModelTree.Put (\x -> ModelTree.apply put { value | challenges = x })) value.challenges

        9 ->
            ModelTree.maybe tree_Chess_Connection (ModelTree.Put (\x -> ModelTree.apply put { value | events = x })) value.events

        10 ->
            ModelTree.maybe tree_Chess_Waiting (ModelTree.Put (\x -> ModelTree.apply put { value | waiting = x })) value.waiting

        11 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | expecting = x })) value.expecting

        12 ->
            ModelTree.maybe tree_Chess_Game (ModelTree.Put (\x -> ModelTree.apply put { value | game = x })) value.game

        13 ->
            tree_Chess_Computer_Model (ModelTree.Put (\x -> ModelTree.apply put { value | computer = x })) value.computer

        14 ->
            ModelTree.maybe tree_Chess_Board_Drag (ModelTree.Put (\x -> ModelTree.apply put { value | drag = x })) value.drag

        15 ->
            ModelTree.maybe tree_Chess_History_Browsing (ModelTree.Put (\x -> ModelTree.apply put { value | browsing = x })) value.browsing

        16 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | error = x })) value.error

        17 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | connectionCount = x })) value.connectionCount

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | retryAt = x })) value.retryAt


tree_Chess_Waiting put value =
    ModelTree.record [ "description", "connection" ] (field_Chess_Waiting put value)


field_Chess_Waiting put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | description = x })) value.description

        _ ->
            tree_Chess_Connection (ModelTree.Put (\x -> ModelTree.apply put { value | connection = x })) value.connection


tree_Chess_Api_Account put value =
    ModelTree.record [ "id", "username" ] (field_Chess_Api_Account put value)


field_Chess_Api_Account put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Chess.UserId.UserId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | username = x })) value.username


tree_Chess_Api_Challenge put value =
    ModelTree.record [ "id", "challengerId", "challenger", "rating", "time", "rated", "variant", "board" ] (field_Chess_Api_Challenge put value)


field_Chess_Api_Challenge put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Chess.GameId.GameId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.opaqueTree "Chess.UserId.UserId" (ModelTree.Put (\x -> ModelTree.apply put { value | challengerId = x })) value.challengerId

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | challenger = x })) value.challenger

        3 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | rating = x })) value.rating

        4 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | time = x })) value.time

        5 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | rated = x })) value.rated

        6 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | variant = x })) value.variant

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | board = x })) value.board


tree_Chess_Api_GameFull put value =
    ModelTree.record [ "id", "white", "black", "variant", "initialFen", "state" ] (field_Chess_Api_GameFull put value)


field_Chess_Api_GameFull put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Chess.GameId.GameId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            tree_Chess_Api_Player (ModelTree.Put (\x -> ModelTree.apply put { value | white = x })) value.white

        2 ->
            tree_Chess_Api_Player (ModelTree.Put (\x -> ModelTree.apply put { value | black = x })) value.black

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | variant = x })) value.variant

        4 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | initialFen = x })) value.initialFen

        _ ->
            tree_Chess_Api_GameState (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state


tree_Chess_Api_GameState put value =
    ModelTree.record [ "moves", "wtime", "btime", "status", "winner", "wdraw", "bdraw", "wtakeback", "btakeback" ] (field_Chess_Api_GameState put value)


field_Chess_Api_GameState put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | moves = x })) value.moves

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | wtime = x })) value.wtime

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | btime = x })) value.btime

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | status = x })) value.status

        4 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | winner = x })) value.winner

        5 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | wdraw = x })) value.wdraw

        6 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | bdraw = x })) value.bdraw

        7 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | wtakeback = x })) value.wtakeback

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | btakeback = x })) value.btakeback


tree_Chess_Api_GameSummary put value =
    ModelTree.record [ "id", "opponent", "isMyTurn", "speed" ] (field_Chess_Api_GameSummary put value)


field_Chess_Api_GameSummary put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Chess.GameId.GameId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | opponent = x })) value.opponent

        2 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | isMyTurn = x })) value.isMyTurn

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | speed = x })) value.speed


tree_Chess_Api_Player put value =
    ModelTree.record [ "id", "name", "rating" ] (field_Chess_Api_Player put value)


field_Chess_Api_Player put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Chess.UserId.UserId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        _ ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | rating = x })) value.rating


tree_Chess_Board_Drag put value =
    ModelTree.record [ "from", "again", "start", "at", "moved", "layout" ] (field_Chess_Board_Drag put value)


field_Chess_Board_Drag put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | from = x })) value.from

        1 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | again = x })) value.again

        2 ->
            tree_Coord_Coord (ModelTree.Put (\x -> ModelTree.apply put { value | start = x })) value.start

        3 ->
            tree_Coord_Coord (ModelTree.Put (\x -> ModelTree.apply put { value | at = x })) value.at

        4 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | moved = x })) value.moved

        _ ->
            tree_Chess_Board_Layout (ModelTree.Put (\x -> ModelTree.apply put { value | layout = x })) value.layout


tree_Chess_Board_Layout put value =
    ModelTree.record [ "squareSize", "copies" ] (field_Chess_Board_Layout put value)


field_Chess_Board_Layout put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | squareSize = x })) value.squareSize

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | copies = x })) value.copies


tree_Chess_Bot_Job put value =
    ModelTree.record [ "level", "seed", "moves", "wraps" ] (field_Chess_Bot_Job put value)


field_Chess_Bot_Job put value i =
    case i of
        0 ->
            tree_Chess_Bot_Level (ModelTree.Put (\x -> ModelTree.apply put { value | level = x })) value.level

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | seed = x })) value.seed

        2 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | moves = x })) value.moves

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | wraps = x })) value.wraps


tree_Chess_Bot_Level put value =
    case value of
        Chess.Bot.Beginner ->
            ModelTree.variant "Beginner" 0 ModelTree.noChild names_Chess_Bot_Level (choose_Chess_Bot_Level put)

        Chess.Bot.Easy ->
            ModelTree.variant "Easy" 0 ModelTree.noChild names_Chess_Bot_Level (choose_Chess_Bot_Level put)

        Chess.Bot.Medium ->
            ModelTree.variant "Medium" 0 ModelTree.noChild names_Chess_Bot_Level (choose_Chess_Bot_Level put)

        Chess.Bot.Hard ->
            ModelTree.variant "Hard" 0 ModelTree.noChild names_Chess_Bot_Level (choose_Chess_Bot_Level put)


names_Chess_Bot_Level =
    [ "Beginner"
    , "Easy"
    , "Medium"
    , "Hard"
    ]


choose_Chess_Bot_Level put i =
    case i of
        0 ->
            ModelTree.apply put Chess.Bot.Beginner

        1 ->
            ModelTree.apply put Chess.Bot.Easy

        2 ->
            ModelTree.apply put Chess.Bot.Medium

        _ ->
            ModelTree.apply put Chess.Bot.Hard


tree_Chess_Computer_Clock put value =
    ModelTree.record [ "white", "black", "increment", "at" ] (field_Chess_Computer_Clock put value)


field_Chess_Computer_Clock put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | white = x })) value.white

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | black = x })) value.black

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | increment = x })) value.increment

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | at = x })) value.at


tree_Chess_Computer_Game put value =
    ModelTree.record [ "level", "side", "seed", "moves", "moveNames", "position", "earlier", "clock", "thinking", "selected", "promoting", "premove", "result", "confirmResign", "sounds" ] (field_Chess_Computer_Game put value)


field_Chess_Computer_Game put value i =
    case i of
        0 ->
            tree_Chess_Bot_Level (ModelTree.Put (\x -> ModelTree.apply put { value | level = x })) value.level

        1 ->
            tree_Chess_Rules_Side (ModelTree.Put (\x -> ModelTree.apply put { value | side = x })) value.side

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | seed = x })) value.seed

        3 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | moves = x })) value.moves

        4 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | moveNames = x })) value.moveNames

        5 ->
            tree_Chess_Rules_Position (ModelTree.Put (\x -> ModelTree.apply put { value | position = x })) value.position

        6 ->
            ModelTree.list tree_Chess_Rules_Position (ModelTree.Put (\x -> ModelTree.apply put { value | earlier = x })) value.earlier

        7 ->
            ModelTree.maybe tree_Chess_Computer_Clock (ModelTree.Put (\x -> ModelTree.apply put { value | clock = x })) value.clock

        8 ->
            ModelTree.maybe tree_Chess_Computer_Thinking (ModelTree.Put (\x -> ModelTree.apply put { value | thinking = x })) value.thinking

        9 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | selected = x })) value.selected

        10 ->
            ModelTree.maybe (\put1 value1 -> ModelTree.fields [ ( "from", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | from = x1 })) value1.from ), ( "to", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | to = x1 })) value1.to ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | promoting = x })) value.promoting

        11 ->
            ModelTree.maybe tree_Chess_Rules_Move (ModelTree.Put (\x -> ModelTree.apply put { value | premove = x })) value.premove

        12 ->
            ModelTree.maybe tree_Chess_Computer_Outcome (ModelTree.Put (\x -> ModelTree.apply put { value | result = x })) value.result

        13 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | confirmResign = x })) value.confirmResign

        _ ->
            tree_Chess_Sounds_Model (ModelTree.Put (\x -> ModelTree.apply put { value | sounds = x })) value.sounds


tree_Chess_Computer_Model put value =
    ModelTree.record [ "level", "side", "minutesTyped", "incrementTyped", "wraps", "settingUp", "game", "jobCount" ] (field_Chess_Computer_Model put value)


field_Chess_Computer_Model put value i =
    case i of
        0 ->
            tree_Chess_Bot_Level (ModelTree.Put (\x -> ModelTree.apply put { value | level = x })) value.level

        1 ->
            ModelTree.maybe tree_Chess_Rules_Side (ModelTree.Put (\x -> ModelTree.apply put { value | side = x })) value.side

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | minutesTyped = x })) value.minutesTyped

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | incrementTyped = x })) value.incrementTyped

        4 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | wraps = x })) value.wraps

        5 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | settingUp = x })) value.settingUp

        6 ->
            ModelTree.maybe tree_Chess_Computer_Game (ModelTree.Put (\x -> ModelTree.apply put { value | game = x })) value.game

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | jobCount = x })) value.jobCount


tree_Chess_Computer_Outcome put value =
    ModelTree.record [ "winner", "why" ] (field_Chess_Computer_Outcome put value)


field_Chess_Computer_Outcome put value i =
    case i of
        0 ->
            ModelTree.maybe tree_Chess_Rules_Side (ModelTree.Put (\x -> ModelTree.apply put { value | winner = x })) value.winner

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | why = x })) value.why


tree_Chess_Computer_Thinking put value =
    ModelTree.record [ "id", "since", "found" ] (field_Chess_Computer_Thinking put value)


field_Chess_Computer_Thinking put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Chess.Computer.JobId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | since = x })) value.since

        _ ->
            ModelTree.maybe tree_Chess_Rules_Move (ModelTree.Put (\x -> ModelTree.apply put { value | found = x })) value.found


tree_Chess_History_Browsing put value =
    ModelTree.record [ "id", "moves" ] (field_Chess_History_Browsing put value)


field_Chess_History_Browsing put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Chess.GameId.GameId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | moves = x })) value.moves


tree_Chess_History_Play put value =
    ModelTree.record [ "name", "uci", "after" ] (field_Chess_History_Play put value)


field_Chess_History_Play put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | uci = x })) value.uci

        _ ->
            tree_Chess_Rules_Position (ModelTree.Put (\x -> ModelTree.apply put { value | after = x })) value.after


tree_Chess_Rules_Castling put value =
    ModelTree.record [ "whiteShort", "whiteLong", "blackShort", "blackLong" ] (field_Chess_Rules_Castling put value)


field_Chess_Rules_Castling put value i =
    case i of
        0 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | whiteShort = x })) value.whiteShort

        1 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | whiteLong = x })) value.whiteLong

        2 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | blackShort = x })) value.blackShort

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | blackLong = x })) value.blackLong


tree_Chess_Rules_Move put value =
    ModelTree.record [ "from", "to", "promotion" ] (field_Chess_Rules_Move put value)


field_Chess_Rules_Move put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | from = x })) value.from

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | to = x })) value.to

        _ ->
            ModelTree.maybe tree_Chess_Rules_PieceKind (ModelTree.Put (\x -> ModelTree.apply put { value | promotion = x })) value.promotion


tree_Chess_Rules_Piece put value =
    ModelTree.record [ "side", "kind" ] (field_Chess_Rules_Piece put value)


field_Chess_Rules_Piece put value i =
    case i of
        0 ->
            tree_Chess_Rules_Side (ModelTree.Put (\x -> ModelTree.apply put { value | side = x })) value.side

        _ ->
            tree_Chess_Rules_PieceKind (ModelTree.Put (\x -> ModelTree.apply put { value | kind = x })) value.kind


tree_Chess_Rules_PieceKind put value =
    case value of
        Chess.Rules.Pawn ->
            ModelTree.variant "Pawn" 0 ModelTree.noChild names_Chess_Rules_PieceKind (choose_Chess_Rules_PieceKind put)

        Chess.Rules.Knight ->
            ModelTree.variant "Knight" 0 ModelTree.noChild names_Chess_Rules_PieceKind (choose_Chess_Rules_PieceKind put)

        Chess.Rules.Bishop ->
            ModelTree.variant "Bishop" 0 ModelTree.noChild names_Chess_Rules_PieceKind (choose_Chess_Rules_PieceKind put)

        Chess.Rules.Rook ->
            ModelTree.variant "Rook" 0 ModelTree.noChild names_Chess_Rules_PieceKind (choose_Chess_Rules_PieceKind put)

        Chess.Rules.Queen ->
            ModelTree.variant "Queen" 0 ModelTree.noChild names_Chess_Rules_PieceKind (choose_Chess_Rules_PieceKind put)

        Chess.Rules.King ->
            ModelTree.variant "King" 0 ModelTree.noChild names_Chess_Rules_PieceKind (choose_Chess_Rules_PieceKind put)


names_Chess_Rules_PieceKind =
    [ "Pawn"
    , "Knight"
    , "Bishop"
    , "Rook"
    , "Queen"
    , "King"
    ]


choose_Chess_Rules_PieceKind put i =
    case i of
        0 ->
            ModelTree.apply put Chess.Rules.Pawn

        1 ->
            ModelTree.apply put Chess.Rules.Knight

        2 ->
            ModelTree.apply put Chess.Rules.Bishop

        3 ->
            ModelTree.apply put Chess.Rules.Rook

        4 ->
            ModelTree.apply put Chess.Rules.Queen

        _ ->
            ModelTree.apply put Chess.Rules.King


tree_Chess_Rules_Position put value =
    ModelTree.record [ "pieces", "turn", "castling", "enPassant", "wraps" ] (field_Chess_Rules_Position put value)


field_Chess_Rules_Position put value i =
    case i of
        0 ->
            ModelTree.dict ModelTree.int tree_Chess_Rules_Piece (ModelTree.Put (\x -> ModelTree.apply put { value | pieces = x })) value.pieces

        1 ->
            tree_Chess_Rules_Side (ModelTree.Put (\x -> ModelTree.apply put { value | turn = x })) value.turn

        2 ->
            tree_Chess_Rules_Castling (ModelTree.Put (\x -> ModelTree.apply put { value | castling = x })) value.castling

        3 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | enPassant = x })) value.enPassant

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | wraps = x })) value.wraps


tree_Chess_Rules_Side put value =
    case value of
        Chess.Rules.White ->
            ModelTree.variant "White" 0 ModelTree.noChild names_Chess_Rules_Side (choose_Chess_Rules_Side put)

        Chess.Rules.Black ->
            ModelTree.variant "Black" 0 ModelTree.noChild names_Chess_Rules_Side (choose_Chess_Rules_Side put)


names_Chess_Rules_Side =
    [ "White"
    , "Black"
    ]


choose_Chess_Rules_Side put i =
    case i of
        0 ->
            ModelTree.apply put Chess.Rules.White

        _ ->
            ModelTree.apply put Chess.Rules.Black


tree_Chess_Sounds_Model put value =
    ModelTree.list (\put1 value1 -> ModelTree.fields [ ( "sound", \() -> tree_Chess_Sounds_Sound (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | sound = x1 })) value1.sound ), ( "at", \() -> ModelTree.posix (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | at = x1 })) value1.at ) ]) put value


tree_Chess_Sounds_Sound put value =
    case value of
        Chess.Sounds.Started ->
            ModelTree.variant "Started" 0 ModelTree.noChild names_Chess_Sounds_Sound (choose_Chess_Sounds_Sound put)

        Chess.Sounds.Moved ->
            ModelTree.variant "Moved" 0 ModelTree.noChild names_Chess_Sounds_Sound (choose_Chess_Sounds_Sound put)

        Chess.Sounds.Captured ->
            ModelTree.variant "Captured" 0 ModelTree.noChild names_Chess_Sounds_Sound (choose_Chess_Sounds_Sound put)

        Chess.Sounds.Checked ->
            ModelTree.variant "Checked" 0 ModelTree.noChild names_Chess_Sounds_Sound (choose_Chess_Sounds_Sound put)

        Chess.Sounds.Ended ->
            ModelTree.variant "Ended" 0 ModelTree.noChild names_Chess_Sounds_Sound (choose_Chess_Sounds_Sound put)


names_Chess_Sounds_Sound =
    [ "Started"
    , "Moved"
    , "Captured"
    , "Checked"
    , "Ended"
    ]


choose_Chess_Sounds_Sound put i =
    case i of
        0 ->
            ModelTree.apply put Chess.Sounds.Started

        1 ->
            ModelTree.apply put Chess.Sounds.Moved

        2 ->
            ModelTree.apply put Chess.Sounds.Captured

        3 ->
            ModelTree.apply put Chess.Sounds.Checked

        _ ->
            ModelTree.apply put Chess.Sounds.Ended


tree_Chess_Stream_Stream put value =
    ModelTree.record [ "buffer", "status", "chunked", "line" ] (field_Chess_Stream_Stream put value)


field_Chess_Stream_Stream put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | buffer = x })) value.buffer

        1 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | status = x })) value.status

        2 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | chunked = x })) value.chunked

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | line = x })) value.line


tree_Chess_Types_ComputerId put value =
    case value of
        Chess.Types.SetUp ->
            ModelTree.variant "SetUp" 0 (args_Chess_Types_ComputerId put value) names_Chess_Types_ComputerId (choose_Chess_Types_ComputerId put)

        Chess.Types.ChooseLevel _ ->
            ModelTree.variant "ChooseLevel" 1 (args_Chess_Types_ComputerId put value) names_Chess_Types_ComputerId (choose_Chess_Types_ComputerId put)

        Chess.Types.ChooseSide _ ->
            ModelTree.variant "ChooseSide" 1 (args_Chess_Types_ComputerId put value) names_Chess_Types_ComputerId (choose_Chess_Types_ComputerId put)

        Chess.Types.MinutesBox ->
            ModelTree.variant "MinutesBox" 0 (args_Chess_Types_ComputerId put value) names_Chess_Types_ComputerId (choose_Chess_Types_ComputerId put)

        Chess.Types.IncrementBox ->
            ModelTree.variant "IncrementBox" 0 (args_Chess_Types_ComputerId put value) names_Chess_Types_ComputerId (choose_Chess_Types_ComputerId put)

        Chess.Types.ToggleWraps ->
            ModelTree.variant "ToggleWraps" 0 (args_Chess_Types_ComputerId put value) names_Chess_Types_ComputerId (choose_Chess_Types_ComputerId put)

        Chess.Types.StartGame ->
            ModelTree.variant "StartGame" 0 (args_Chess_Types_ComputerId put value) names_Chess_Types_ComputerId (choose_Chess_Types_ComputerId put)

        Chess.Types.ResignGame ->
            ModelTree.variant "ResignGame" 0 (args_Chess_Types_ComputerId put value) names_Chess_Types_ComputerId (choose_Chess_Types_ComputerId put)

        Chess.Types.CancelResignGame ->
            ModelTree.variant "CancelResignGame" 0 (args_Chess_Types_ComputerId put value) names_Chess_Types_ComputerId (choose_Chess_Types_ComputerId put)

        Chess.Types.TakeBack ->
            ModelTree.variant "TakeBack" 0 (args_Chess_Types_ComputerId put value) names_Chess_Types_ComputerId (choose_Chess_Types_ComputerId put)

        Chess.Types.NewGame ->
            ModelTree.variant "NewGame" 0 (args_Chess_Types_ComputerId put value) names_Chess_Types_ComputerId (choose_Chess_Types_ComputerId put)

        Chess.Types.LeaveGame ->
            ModelTree.variant "LeaveGame" 0 (args_Chess_Types_ComputerId put value) names_Chess_Types_ComputerId (choose_Chess_Types_ComputerId put)


args_Chess_Types_ComputerId put value i =
    case value of
        Chess.Types.SetUp ->
            ModelTree.noChild i

        Chess.Types.ChooseLevel a0 ->
            tree_Chess_Bot_Level (ModelTree.Put (\new -> ModelTree.apply put (Chess.Types.ChooseLevel new))) a0

        Chess.Types.ChooseSide a0 ->
            ModelTree.maybe tree_Chess_Rules_Side (ModelTree.Put (\new -> ModelTree.apply put (Chess.Types.ChooseSide new))) a0

        Chess.Types.MinutesBox ->
            ModelTree.noChild i

        Chess.Types.IncrementBox ->
            ModelTree.noChild i

        Chess.Types.ToggleWraps ->
            ModelTree.noChild i

        Chess.Types.StartGame ->
            ModelTree.noChild i

        Chess.Types.ResignGame ->
            ModelTree.noChild i

        Chess.Types.CancelResignGame ->
            ModelTree.noChild i

        Chess.Types.TakeBack ->
            ModelTree.noChild i

        Chess.Types.NewGame ->
            ModelTree.noChild i

        Chess.Types.LeaveGame ->
            ModelTree.noChild i


names_Chess_Types_ComputerId =
    [ "SetUp"
    , "MinutesBox"
    , "IncrementBox"
    , "ToggleWraps"
    , "StartGame"
    , "ResignGame"
    , "CancelResignGame"
    , "TakeBack"
    , "NewGame"
    , "LeaveGame"
    ]


choose_Chess_Types_ComputerId put i =
    case i of
        0 ->
            ModelTree.apply put Chess.Types.SetUp

        1 ->
            ModelTree.apply put Chess.Types.MinutesBox

        2 ->
            ModelTree.apply put Chess.Types.IncrementBox

        3 ->
            ModelTree.apply put Chess.Types.ToggleWraps

        4 ->
            ModelTree.apply put Chess.Types.StartGame

        5 ->
            ModelTree.apply put Chess.Types.ResignGame

        6 ->
            ModelTree.apply put Chess.Types.CancelResignGame

        7 ->
            ModelTree.apply put Chess.Types.TakeBack

        8 ->
            ModelTree.apply put Chess.Types.NewGame

        _ ->
            ModelTree.apply put Chess.Types.LeaveGame


tree_Chess_Types_UiId put value =
    case value of
        Chess.Types.TokenBox ->
            ModelTree.variant "TokenBox" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.LogIn ->
            ModelTree.variant "LogIn" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.LogOut ->
            ModelTree.variant "LogOut" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.ChooseTime _ ->
            ModelTree.variant "ChooseTime" 1 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.ToggleRated ->
            ModelTree.variant "ToggleRated" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.FindOpponent ->
            ModelTree.variant "FindOpponent" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.ChallengeBox ->
            ModelTree.variant "ChallengeBox" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.SendChallenge ->
            ModelTree.variant "SendChallenge" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.CancelWaiting ->
            ModelTree.variant "CancelWaiting" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.AcceptChallenge _ ->
            ModelTree.variant "AcceptChallenge" 1 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.DeclineChallenge _ ->
            ModelTree.variant "DeclineChallenge" 1 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.OpenGame _ ->
            ModelTree.variant "OpenGame" 1 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.Square _ ->
            ModelTree.variant "Square" 1 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.SquareCopy _ _ ->
            ModelTree.variant "SquareCopy" 2 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.Promote _ ->
            ModelTree.variant "Promote" 1 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.CancelPromotion ->
            ModelTree.variant "CancelPromotion" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.ShowMove _ ->
            ModelTree.variant "ShowMove" 1 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.MovesViewport ->
            ModelTree.variant "MovesViewport" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.Resign ->
            ModelTree.variant "Resign" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.CancelResign ->
            ModelTree.variant "CancelResign" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.Abort ->
            ModelTree.variant "Abort" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.OfferDraw ->
            ModelTree.variant "OfferDraw" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.DeclineDraw ->
            ModelTree.variant "DeclineDraw" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.AcceptTakeback ->
            ModelTree.variant "AcceptTakeback" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.DeclineTakeback ->
            ModelTree.variant "DeclineTakeback" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.ClaimWin ->
            ModelTree.variant "ClaimWin" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.BackToLobby ->
            ModelTree.variant "BackToLobby" 0 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)

        Chess.Types.Computer _ ->
            ModelTree.variant "Computer" 1 (args_Chess_Types_UiId put value) names_Chess_Types_UiId (choose_Chess_Types_UiId put)


args_Chess_Types_UiId put value i =
    case value of
        Chess.Types.TokenBox ->
            ModelTree.noChild i

        Chess.Types.LogIn ->
            ModelTree.noChild i

        Chess.Types.LogOut ->
            ModelTree.noChild i

        Chess.Types.ChooseTime a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Chess.Types.ChooseTime new))) a0

        Chess.Types.ToggleRated ->
            ModelTree.noChild i

        Chess.Types.FindOpponent ->
            ModelTree.noChild i

        Chess.Types.ChallengeBox ->
            ModelTree.noChild i

        Chess.Types.SendChallenge ->
            ModelTree.noChild i

        Chess.Types.CancelWaiting ->
            ModelTree.noChild i

        Chess.Types.AcceptChallenge a0 ->
            ModelTree.opaqueTree "Chess.GameId.GameId" (ModelTree.Put (\new -> ModelTree.apply put (Chess.Types.AcceptChallenge new))) a0

        Chess.Types.DeclineChallenge a0 ->
            ModelTree.opaqueTree "Chess.GameId.GameId" (ModelTree.Put (\new -> ModelTree.apply put (Chess.Types.DeclineChallenge new))) a0

        Chess.Types.OpenGame a0 ->
            ModelTree.opaqueTree "Chess.GameId.GameId" (ModelTree.Put (\new -> ModelTree.apply put (Chess.Types.OpenGame new))) a0

        Chess.Types.Square a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Chess.Types.Square new))) a0

        Chess.Types.SquareCopy a0 a1 ->
            case i of
                0 ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Chess.Types.SquareCopy new a1))) a0

                _ ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Chess.Types.SquareCopy a0 new))) a1

        Chess.Types.Promote a0 ->
            tree_Chess_Rules_PieceKind (ModelTree.Put (\new -> ModelTree.apply put (Chess.Types.Promote new))) a0

        Chess.Types.CancelPromotion ->
            ModelTree.noChild i

        Chess.Types.ShowMove a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Chess.Types.ShowMove new))) a0

        Chess.Types.MovesViewport ->
            ModelTree.noChild i

        Chess.Types.Resign ->
            ModelTree.noChild i

        Chess.Types.CancelResign ->
            ModelTree.noChild i

        Chess.Types.Abort ->
            ModelTree.noChild i

        Chess.Types.OfferDraw ->
            ModelTree.noChild i

        Chess.Types.DeclineDraw ->
            ModelTree.noChild i

        Chess.Types.AcceptTakeback ->
            ModelTree.noChild i

        Chess.Types.DeclineTakeback ->
            ModelTree.noChild i

        Chess.Types.ClaimWin ->
            ModelTree.noChild i

        Chess.Types.BackToLobby ->
            ModelTree.noChild i

        Chess.Types.Computer a0 ->
            tree_Chess_Types_ComputerId (ModelTree.Put (\new -> ModelTree.apply put (Chess.Types.Computer new))) a0


names_Chess_Types_UiId =
    [ "TokenBox"
    , "LogIn"
    , "LogOut"
    , "ToggleRated"
    , "FindOpponent"
    , "ChallengeBox"
    , "SendChallenge"
    , "CancelWaiting"
    , "CancelPromotion"
    , "MovesViewport"
    , "Resign"
    , "CancelResign"
    , "Abort"
    , "OfferDraw"
    , "DeclineDraw"
    , "AcceptTakeback"
    , "DeclineTakeback"
    , "ClaimWin"
    , "BackToLobby"
    ]


choose_Chess_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Chess.Types.TokenBox

        1 ->
            ModelTree.apply put Chess.Types.LogIn

        2 ->
            ModelTree.apply put Chess.Types.LogOut

        3 ->
            ModelTree.apply put Chess.Types.ToggleRated

        4 ->
            ModelTree.apply put Chess.Types.FindOpponent

        5 ->
            ModelTree.apply put Chess.Types.ChallengeBox

        6 ->
            ModelTree.apply put Chess.Types.SendChallenge

        7 ->
            ModelTree.apply put Chess.Types.CancelWaiting

        8 ->
            ModelTree.apply put Chess.Types.CancelPromotion

        9 ->
            ModelTree.apply put Chess.Types.MovesViewport

        10 ->
            ModelTree.apply put Chess.Types.Resign

        11 ->
            ModelTree.apply put Chess.Types.CancelResign

        12 ->
            ModelTree.apply put Chess.Types.Abort

        13 ->
            ModelTree.apply put Chess.Types.OfferDraw

        14 ->
            ModelTree.apply put Chess.Types.DeclineDraw

        15 ->
            ModelTree.apply put Chess.Types.AcceptTakeback

        16 ->
            ModelTree.apply put Chess.Types.DeclineTakeback

        17 ->
            ModelTree.apply put Chess.Types.ClaimWin

        _ ->
            ModelTree.apply put Chess.Types.BackToLobby


tree_Code_Model put value =
    ModelTree.record [ "head", "module_", "saved", "removed", "stashes", "nextId", "program", "asked", "build", "showErrors", "committing", "git", "githubApiKey", "showOptions", "newApp", "finding", "findOptions", "back", "forward", "lastPlace", "moduleSearch", "showModules", "lastShift", "lastKey", "usages", "actions", "suggesting", "histories", "shared", "confirmUndo" ] (field_Code_Model put value)


field_Code_Model put value i =
    case i of
        0 ->
            tree_Code_Types_Head (ModelTree.Put (\x -> ModelTree.apply put { value | head = x })) value.head

        1 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | module_ = x })) value.module_

        2 ->
            ModelTree.seqDict ModelTree.string (ModelTree.opaqueTree "Code.Module.Module") (ModelTree.Put (\x -> ModelTree.apply put { value | saved = x })) value.saved

        3 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | removed = x })) value.removed

        4 ->
            ModelTree.list tree_Code_Types_Stash (ModelTree.Put (\x -> ModelTree.apply put { value | stashes = x })) value.stashes

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | nextId = x })) value.nextId

        6 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | program = x })) value.program

        7 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | asked = x })) value.asked

        8 ->
            ModelTree.maybe tree_Code_Types_BuildStatus (ModelTree.Put (\x -> ModelTree.apply put { value | build = x })) value.build

        9 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | showErrors = x })) value.showErrors

        10 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | committing = x })) value.committing

        11 ->
            tree_Code_Types_Git (ModelTree.Put (\x -> ModelTree.apply put { value | git = x })) value.git

        12 ->
            ModelTree.maybe (ModelTree.opaqueTree "GithubApiKey.GithubApiKey") (ModelTree.Put (\x -> ModelTree.apply put { value | githubApiKey = x })) value.githubApiKey

        13 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | showOptions = x })) value.showOptions

        14 ->
            ModelTree.maybe (\put1 value1 -> ModelTree.fields [ ( "problem", \() -> ModelTree.maybe ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | problem = x1 })) value1.problem ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | newApp = x })) value.newApp

        15 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | finding = x })) value.finding

        16 ->
            tree_CodeEditor_Document_SearchOptions (ModelTree.Put (\x -> ModelTree.apply put { value | findOptions = x })) value.findOptions

        17 ->
            ModelTree.list tree_Code_Types_Place (ModelTree.Put (\x -> ModelTree.apply put { value | back = x })) value.back

        18 ->
            ModelTree.list tree_Code_Types_Place (ModelTree.Put (\x -> ModelTree.apply put { value | forward = x })) value.forward

        19 ->
            ModelTree.maybe tree_Code_Types_Place (ModelTree.Put (\x -> ModelTree.apply put { value | lastPlace = x })) value.lastPlace

        20 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | moduleSearch = x })) value.moduleSearch

        21 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | showModules = x })) value.showModules

        22 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | lastShift = x })) value.lastShift

        23 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | lastKey = x })) value.lastKey

        24 ->
            ModelTree.maybe tree_Code_Types_UsageList (ModelTree.Put (\x -> ModelTree.apply put { value | usages = x })) value.usages

        25 ->
            ModelTree.maybe tree_Code_Types_Actions (ModelTree.Put (\x -> ModelTree.apply put { value | actions = x })) value.actions

        26 ->
            ModelTree.opaqueTree "Code.Suggestions" (ModelTree.Put (\x -> ModelTree.apply put { value | suggesting = x })) value.suggesting

        27 ->
            ModelTree.seqDict ModelTree.string tree_CodeEditor_History (ModelTree.Put (\x -> ModelTree.apply put { value | histories = x })) value.histories

        28 ->
            ModelTree.seqDict ModelTree.int tree_Code_Undo_Shared (ModelTree.Put (\x -> ModelTree.apply put { value | shared = x })) value.shared

        _ ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | confirmUndo = x })) value.confirmUndo


tree_Code_Annotate_Inferred put value =
    ModelTree.record [ "line", "annotation", "imports", "importLine" ] (field_Code_Annotate_Inferred put value)


field_Code_Annotate_Inferred put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | line = x })) value.line

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | annotation = x })) value.annotation

        2 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | imports = x })) value.imports

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | importLine = x })) value.importLine


tree_Code_Fields_KnownAlias put value =
    ModelTree.record [ "module_", "alias", "fields", "closed" ] (field_Code_Fields_KnownAlias put value)


field_Code_Fields_KnownAlias put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | module_ = x })) value.module_

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | alias = x })) value.alias

        2 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | fields = x })) value.fields

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | closed = x })) value.closed


tree_Code_Index_Usage put value =
    ModelTree.record [ "module_", "position", "line", "text" ] (field_Code_Index_Usage put value)


field_Code_Index_Usage put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | module_ = x })) value.module_

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | position = x })) value.position

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | line = x })) value.line

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text


tree_Code_Types_Actions put value =
    ModelTree.record [ "module_", "declaration", "unannotated", "step" ] (field_Code_Types_Actions put value)


field_Code_Types_Actions put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | module_ = x })) value.module_

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | declaration = x })) value.declaration

        2 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | unannotated = x })) value.unannotated

        _ ->
            tree_Code_Types_ActionsStep (ModelTree.Put (\x -> ModelTree.apply put { value | step = x })) value.step


tree_Code_Types_ActionsStep put value =
    case value of
        Code.Types.ChoosingAction _ ->
            ModelTree.variant "ChoosingAction" 1 (args_Code_Types_ActionsStep put value) names_Code_Types_ActionsStep (choose_Code_Types_ActionsStep put)

        Code.Types.ChoosingModule _ _ ->
            ModelTree.variant "ChoosingModule" 2 (args_Code_Types_ActionsStep put value) names_Code_Types_ActionsStep (choose_Code_Types_ActionsStep put)

        Code.Types.Renaming ->
            ModelTree.variant "Renaming" 0 (args_Code_Types_ActionsStep put value) names_Code_Types_ActionsStep (choose_Code_Types_ActionsStep put)

        Code.Types.WritingMigration _ _ ->
            ModelTree.variant "WritingMigration" 2 (args_Code_Types_ActionsStep put value) names_Code_Types_ActionsStep (choose_Code_Types_ActionsStep put)

        Code.Types.ActionMessage _ _ ->
            ModelTree.variant "ActionMessage" 2 (args_Code_Types_ActionsStep put value) names_Code_Types_ActionsStep (choose_Code_Types_ActionsStep put)


args_Code_Types_ActionsStep put value i =
    case value of
        Code.Types.ChoosingAction a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.ChoosingAction new))) a0

        Code.Types.ChoosingModule a0 a1 ->
            case i of
                0 ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.ChoosingModule new a1))) a0

                _ ->
                    ModelTree.list ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.ChoosingModule a0 new))) a1

        Code.Types.Renaming ->
            ModelTree.noChild i

        Code.Types.WritingMigration a0 a1 ->
            case i of
                0 ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.WritingMigration new a1))) a0

                _ ->
                    ModelTree.list (ModelTree.tuple2 ModelTree.string ModelTree.string) (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.WritingMigration a0 new))) a1

        Code.Types.ActionMessage a0 a1 ->
            case i of
                0 ->
                    ModelTree.bool (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.ActionMessage new a1))) a0

                _ ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.ActionMessage a0 new))) a1


names_Code_Types_ActionsStep =
    [ "Renaming"
    ]


choose_Code_Types_ActionsStep put _ =
    ModelTree.apply put Code.Types.Renaming


tree_Code_Types_BuildStatus put value =
    case value of
        Code.Types.BuildRunning _ ->
            ModelTree.variant "BuildRunning" 1 (args_Code_Types_BuildStatus put value) [] (ModelTree.unchanged put value)

        Code.Types.BuildFailed _ _ ->
            ModelTree.variant "BuildFailed" 2 (args_Code_Types_BuildStatus put value) [] (ModelTree.unchanged put value)

        Code.Types.Built _ ->
            ModelTree.variant "Built" 1 (args_Code_Types_BuildStatus put value) [] (ModelTree.unchanged put value)


args_Code_Types_BuildStatus put value i =
    case value of
        Code.Types.BuildRunning a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.BuildRunning new))) a0

        Code.Types.BuildFailed a0 a1 ->
            case i of
                0 ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.BuildFailed new a1))) a0

                _ ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.BuildFailed a0 new))) a1

        Code.Types.Built a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.Built new))) a0


tree_Code_Types_Git put value =
    ModelTree.record [ "status", "requests" ] (field_Code_Types_Git put value)


field_Code_Types_Git put value i =
    case i of
        0 ->
            tree_Code_Types_GitStatus (ModelTree.Put (\x -> ModelTree.apply put { value | status = x })) value.status

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | requests = x })) value.requests


tree_Code_Types_GitStatus put value =
    case value of
        Code.Types.GitIdle ->
            ModelTree.variant "GitIdle" 0 (args_Code_Types_GitStatus put value) names_Code_Types_GitStatus (choose_Code_Types_GitStatus put)

        Code.Types.GitWorking _ ->
            ModelTree.variant "GitWorking" 1 (args_Code_Types_GitStatus put value) names_Code_Types_GitStatus (choose_Code_Types_GitStatus put)

        Code.Types.GitPushed _ _ ->
            ModelTree.variant "GitPushed" 2 (args_Code_Types_GitStatus put value) names_Code_Types_GitStatus (choose_Code_Types_GitStatus put)

        Code.Types.GitFailed _ _ ->
            ModelTree.variant "GitFailed" 2 (args_Code_Types_GitStatus put value) names_Code_Types_GitStatus (choose_Code_Types_GitStatus put)


args_Code_Types_GitStatus put value i =
    case value of
        Code.Types.GitIdle ->
            ModelTree.noChild i

        Code.Types.GitWorking a0 ->
            tree_Code_Types_GitWork (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.GitWorking new))) a0

        Code.Types.GitPushed a0 a1 ->
            case i of
                0 ->
                    ModelTree.opaqueTree "Git.CommitHash.CommitHash" (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.GitPushed new a1))) a0

                _ ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.GitPushed a0 new))) a1

        Code.Types.GitFailed a0 a1 ->
            case i of
                0 ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.GitFailed new a1))) a0

                _ ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.GitFailed a0 new))) a1


names_Code_Types_GitStatus =
    [ "GitIdle"
    ]


choose_Code_Types_GitStatus put _ =
    ModelTree.apply put Code.Types.GitIdle


tree_Code_Types_GitStep put value =
    case value of
        Code.Types.GettingBase ->
            ModelTree.variant "GettingBase" 0 (args_Code_Types_GitStep put value) names_Code_Types_GitStep (choose_Code_Types_GitStep put)

        Code.Types.SendingFile _ ->
            ModelTree.variant "SendingFile" 1 (args_Code_Types_GitStep put value) names_Code_Types_GitStep (choose_Code_Types_GitStep put)

        Code.Types.MakingTree ->
            ModelTree.variant "MakingTree" 0 (args_Code_Types_GitStep put value) names_Code_Types_GitStep (choose_Code_Types_GitStep put)

        Code.Types.MakingCommit ->
            ModelTree.variant "MakingCommit" 0 (args_Code_Types_GitStep put value) names_Code_Types_GitStep (choose_Code_Types_GitStep put)

        Code.Types.Pushing _ ->
            ModelTree.variant "Pushing" 1 (args_Code_Types_GitStep put value) names_Code_Types_GitStep (choose_Code_Types_GitStep put)

        Code.Types.MakingBranch _ _ ->
            ModelTree.variant "MakingBranch" 2 (args_Code_Types_GitStep put value) names_Code_Types_GitStep (choose_Code_Types_GitStep put)


args_Code_Types_GitStep put value i =
    case value of
        Code.Types.GettingBase ->
            ModelTree.noChild i

        Code.Types.SendingFile a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "baseTree", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | baseTree = x1 })) value1.baseTree ), ( "path", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | path = x1 })) value1.path ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.SendingFile new))) a0

        Code.Types.MakingTree ->
            ModelTree.noChild i

        Code.Types.MakingCommit ->
            ModelTree.noChild i

        Code.Types.Pushing a0 ->
            ModelTree.opaqueTree "Git.CommitHash.CommitHash" (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.Pushing new))) a0

        Code.Types.MakingBranch a0 a1 ->
            case i of
                0 ->
                    ModelTree.opaqueTree "Git.CommitHash.CommitHash" (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.MakingBranch new a1))) a0

                _ ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.MakingBranch a0 new))) a1


names_Code_Types_GitStep =
    [ "GettingBase"
    , "MakingTree"
    , "MakingCommit"
    ]


choose_Code_Types_GitStep put i =
    case i of
        0 ->
            ModelTree.apply put Code.Types.GettingBase

        1 ->
            ModelTree.apply put Code.Types.MakingTree

        _ ->
            ModelTree.apply put Code.Types.MakingCommit


tree_Code_Types_GitWork put value =
    ModelTree.record [ "request", "step", "token", "message", "base", "branch", "modules", "removed", "files", "blobs" ] (field_Code_Types_GitWork put value)


field_Code_Types_GitWork put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | request = x })) value.request

        1 ->
            tree_Code_Types_GitStep (ModelTree.Put (\x -> ModelTree.apply put { value | step = x })) value.step

        2 ->
            ModelTree.opaqueTree "GithubApiKey.GithubApiKey" (ModelTree.Put (\x -> ModelTree.apply put { value | token = x })) value.token

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | message = x })) value.message

        4 ->
            ModelTree.opaqueTree "Git.CommitHash.CommitHash" (ModelTree.Put (\x -> ModelTree.apply put { value | base = x })) value.base

        5 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | branch = x })) value.branch

        6 ->
            ModelTree.seqDict ModelTree.string ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | modules = x })) value.modules

        7 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | removed = x })) value.removed

        8 ->
            ModelTree.list (ModelTree.tuple2 ModelTree.string (ModelTree.largeData ModelTree.bytes)) (ModelTree.Put (\x -> ModelTree.apply put { value | files = x })) value.files

        _ ->
            ModelTree.list (ModelTree.tuple2 ModelTree.string ModelTree.string) (ModelTree.Put (\x -> ModelTree.apply put { value | blobs = x })) value.blobs


tree_Code_Types_Head put value =
    ModelTree.record [ "commit", "branch", "files" ] (field_Code_Types_Head put value)


field_Code_Types_Head put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Git.CommitHash.CommitHash" (ModelTree.Put (\x -> ModelTree.apply put { value | commit = x })) value.commit

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | branch = x })) value.branch

        _ ->
            ModelTree.seqDict ModelTree.string (ModelTree.opaqueTree "Code.Module.Module") (ModelTree.Put (\x -> ModelTree.apply put { value | files = x })) value.files


tree_Code_Types_Place put value =
    ModelTree.record [ "module_", "position", "line" ] (field_Code_Types_Place put value)


field_Code_Types_Place put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | module_ = x })) value.module_

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | position = x })) value.position

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | line = x })) value.line


tree_Code_Types_Stash put value =
    ModelTree.record [ "id", "commit", "branch", "saved", "removed", "base", "baseKnown", "reason" ] (field_Code_Types_Stash put value)


field_Code_Types_Stash put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Code.StashId.StashId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.opaqueTree "Git.CommitHash.CommitHash" (ModelTree.Put (\x -> ModelTree.apply put { value | commit = x })) value.commit

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | branch = x })) value.branch

        3 ->
            ModelTree.seqDict ModelTree.string (ModelTree.opaqueTree "Code.Module.Module") (ModelTree.Put (\x -> ModelTree.apply put { value | saved = x })) value.saved

        4 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | removed = x })) value.removed

        5 ->
            ModelTree.seqDict ModelTree.string (ModelTree.opaqueTree "Code.Module.Module") (ModelTree.Put (\x -> ModelTree.apply put { value | base = x })) value.base

        6 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | baseKnown = x })) value.baseKnown

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | reason = x })) value.reason


tree_Code_Types_UiId put value =
    case value of
        Code.Types.AroundText ->
            ModelTree.variant "AroundText" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.Input ->
            ModelTree.variant "Input" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.ModulesViewport ->
            ModelTree.variant "ModulesViewport" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.ModulesButton ->
            ModelTree.variant "ModulesButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.ModulesPanel ->
            ModelTree.variant "ModulesPanel" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.ModuleSearchInput ->
            ModelTree.variant "ModuleSearchInput" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.ModuleButton _ ->
            ModelTree.variant "ModuleButton" 1 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.SaveButton ->
            ModelTree.variant "SaveButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.RevertButton ->
            ModelTree.variant "RevertButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.BuildButton ->
            ModelTree.variant "BuildButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.DeployedButton ->
            ModelTree.variant "DeployedButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.ErrorsCloseButton ->
            ModelTree.variant "ErrorsCloseButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.ErrorsViewport ->
            ModelTree.variant "ErrorsViewport" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.CommitButton ->
            ModelTree.variant "CommitButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.CommitCloseButton ->
            ModelTree.variant "CommitCloseButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.CommitViewport ->
            ModelTree.variant "CommitViewport" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.SetTokenButton ->
            ModelTree.variant "SetTokenButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.MessageInput ->
            ModelTree.variant "MessageInput" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.PushButton ->
            ModelTree.variant "PushButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.OptionsButton ->
            ModelTree.variant "OptionsButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.OptionsCloseButton ->
            ModelTree.variant "OptionsCloseButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.OptionsViewport ->
            ModelTree.variant "OptionsViewport" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.TokenInput ->
            ModelTree.variant "TokenInput" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.SaveTokenButton ->
            ModelTree.variant "SaveTokenButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.FindInput ->
            ModelTree.variant "FindInput" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.MatchCaseCheckbox ->
            ModelTree.variant "MatchCaseCheckbox" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.WholeWordCheckbox ->
            ModelTree.variant "WholeWordCheckbox" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.ReplaceInput ->
            ModelTree.variant "ReplaceInput" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.FindPreviousButton ->
            ModelTree.variant "FindPreviousButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.FindNextButton ->
            ModelTree.variant "FindNextButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.ReplaceButton ->
            ModelTree.variant "ReplaceButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.ReplaceAllButton ->
            ModelTree.variant "ReplaceAllButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.FindCloseButton ->
            ModelTree.variant "FindCloseButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.UsagesViewport ->
            ModelTree.variant "UsagesViewport" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.UsageButton _ ->
            ModelTree.variant "UsageButton" 1 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.UsagesCloseButton ->
            ModelTree.variant "UsagesCloseButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.ProblemsViewport ->
            ModelTree.variant "ProblemsViewport" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.NextProblem ->
            ModelTree.variant "NextProblem" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.FixButton ->
            ModelTree.variant "FixButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.ActionButton _ ->
            ModelTree.variant "ActionButton" 1 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.MoveTargetInput ->
            ModelTree.variant "MoveTargetInput" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.MoveTargetButton _ ->
            ModelTree.variant "MoveTargetButton" 1 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.SuggestionButton _ ->
            ModelTree.variant "SuggestionButton" 1 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.RenameInput ->
            ModelTree.variant "RenameInput" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.MigrationTypeInput ->
            ModelTree.variant "MigrationTypeInput" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.NewAppButton ->
            ModelTree.variant "NewAppButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.NewAppViewport ->
            ModelTree.variant "NewAppViewport" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.NewAppInput ->
            ModelTree.variant "NewAppInput" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.NewAppCreateButton ->
            ModelTree.variant "NewAppCreateButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)

        Code.Types.NewAppCloseButton ->
            ModelTree.variant "NewAppCloseButton" 0 (args_Code_Types_UiId put value) names_Code_Types_UiId (choose_Code_Types_UiId put)


args_Code_Types_UiId put value i =
    case value of
        Code.Types.AroundText ->
            ModelTree.noChild i

        Code.Types.Input ->
            ModelTree.noChild i

        Code.Types.ModulesViewport ->
            ModelTree.noChild i

        Code.Types.ModulesButton ->
            ModelTree.noChild i

        Code.Types.ModulesPanel ->
            ModelTree.noChild i

        Code.Types.ModuleSearchInput ->
            ModelTree.noChild i

        Code.Types.ModuleButton a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.ModuleButton new))) a0

        Code.Types.SaveButton ->
            ModelTree.noChild i

        Code.Types.RevertButton ->
            ModelTree.noChild i

        Code.Types.BuildButton ->
            ModelTree.noChild i

        Code.Types.DeployedButton ->
            ModelTree.noChild i

        Code.Types.ErrorsCloseButton ->
            ModelTree.noChild i

        Code.Types.ErrorsViewport ->
            ModelTree.noChild i

        Code.Types.CommitButton ->
            ModelTree.noChild i

        Code.Types.CommitCloseButton ->
            ModelTree.noChild i

        Code.Types.CommitViewport ->
            ModelTree.noChild i

        Code.Types.SetTokenButton ->
            ModelTree.noChild i

        Code.Types.MessageInput ->
            ModelTree.noChild i

        Code.Types.PushButton ->
            ModelTree.noChild i

        Code.Types.OptionsButton ->
            ModelTree.noChild i

        Code.Types.OptionsCloseButton ->
            ModelTree.noChild i

        Code.Types.OptionsViewport ->
            ModelTree.noChild i

        Code.Types.TokenInput ->
            ModelTree.noChild i

        Code.Types.SaveTokenButton ->
            ModelTree.noChild i

        Code.Types.FindInput ->
            ModelTree.noChild i

        Code.Types.MatchCaseCheckbox ->
            ModelTree.noChild i

        Code.Types.WholeWordCheckbox ->
            ModelTree.noChild i

        Code.Types.ReplaceInput ->
            ModelTree.noChild i

        Code.Types.FindPreviousButton ->
            ModelTree.noChild i

        Code.Types.FindNextButton ->
            ModelTree.noChild i

        Code.Types.ReplaceButton ->
            ModelTree.noChild i

        Code.Types.ReplaceAllButton ->
            ModelTree.noChild i

        Code.Types.FindCloseButton ->
            ModelTree.noChild i

        Code.Types.UsagesViewport ->
            ModelTree.noChild i

        Code.Types.UsageButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.UsageButton new))) a0

        Code.Types.UsagesCloseButton ->
            ModelTree.noChild i

        Code.Types.ProblemsViewport ->
            ModelTree.noChild i

        Code.Types.NextProblem ->
            ModelTree.noChild i

        Code.Types.FixButton ->
            ModelTree.noChild i

        Code.Types.ActionButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.ActionButton new))) a0

        Code.Types.MoveTargetInput ->
            ModelTree.noChild i

        Code.Types.MoveTargetButton a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.MoveTargetButton new))) a0

        Code.Types.SuggestionButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Code.Types.SuggestionButton new))) a0

        Code.Types.RenameInput ->
            ModelTree.noChild i

        Code.Types.MigrationTypeInput ->
            ModelTree.noChild i

        Code.Types.NewAppButton ->
            ModelTree.noChild i

        Code.Types.NewAppViewport ->
            ModelTree.noChild i

        Code.Types.NewAppInput ->
            ModelTree.noChild i

        Code.Types.NewAppCreateButton ->
            ModelTree.noChild i

        Code.Types.NewAppCloseButton ->
            ModelTree.noChild i


names_Code_Types_UiId =
    [ "AroundText"
    , "Input"
    , "ModulesViewport"
    , "ModulesButton"
    , "ModulesPanel"
    , "ModuleSearchInput"
    , "SaveButton"
    , "RevertButton"
    , "BuildButton"
    , "DeployedButton"
    , "ErrorsCloseButton"
    , "ErrorsViewport"
    , "CommitButton"
    , "CommitCloseButton"
    , "CommitViewport"
    , "SetTokenButton"
    , "MessageInput"
    , "PushButton"
    , "OptionsButton"
    , "OptionsCloseButton"
    , "OptionsViewport"
    , "TokenInput"
    , "SaveTokenButton"
    , "FindInput"
    , "MatchCaseCheckbox"
    , "WholeWordCheckbox"
    , "ReplaceInput"
    , "FindPreviousButton"
    , "FindNextButton"
    , "ReplaceButton"
    , "ReplaceAllButton"
    , "FindCloseButton"
    , "UsagesViewport"
    , "UsagesCloseButton"
    , "ProblemsViewport"
    , "NextProblem"
    , "FixButton"
    , "MoveTargetInput"
    , "RenameInput"
    , "MigrationTypeInput"
    , "NewAppButton"
    , "NewAppViewport"
    , "NewAppInput"
    , "NewAppCreateButton"
    , "NewAppCloseButton"
    ]


choose_Code_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Code.Types.AroundText

        1 ->
            ModelTree.apply put Code.Types.Input

        2 ->
            ModelTree.apply put Code.Types.ModulesViewport

        3 ->
            ModelTree.apply put Code.Types.ModulesButton

        4 ->
            ModelTree.apply put Code.Types.ModulesPanel

        5 ->
            ModelTree.apply put Code.Types.ModuleSearchInput

        6 ->
            ModelTree.apply put Code.Types.SaveButton

        7 ->
            ModelTree.apply put Code.Types.RevertButton

        8 ->
            ModelTree.apply put Code.Types.BuildButton

        9 ->
            ModelTree.apply put Code.Types.DeployedButton

        10 ->
            ModelTree.apply put Code.Types.ErrorsCloseButton

        11 ->
            ModelTree.apply put Code.Types.ErrorsViewport

        12 ->
            ModelTree.apply put Code.Types.CommitButton

        13 ->
            ModelTree.apply put Code.Types.CommitCloseButton

        14 ->
            ModelTree.apply put Code.Types.CommitViewport

        15 ->
            ModelTree.apply put Code.Types.SetTokenButton

        16 ->
            ModelTree.apply put Code.Types.MessageInput

        17 ->
            ModelTree.apply put Code.Types.PushButton

        18 ->
            ModelTree.apply put Code.Types.OptionsButton

        19 ->
            ModelTree.apply put Code.Types.OptionsCloseButton

        20 ->
            ModelTree.apply put Code.Types.OptionsViewport

        21 ->
            ModelTree.apply put Code.Types.TokenInput

        22 ->
            ModelTree.apply put Code.Types.SaveTokenButton

        23 ->
            ModelTree.apply put Code.Types.FindInput

        24 ->
            ModelTree.apply put Code.Types.MatchCaseCheckbox

        25 ->
            ModelTree.apply put Code.Types.WholeWordCheckbox

        26 ->
            ModelTree.apply put Code.Types.ReplaceInput

        27 ->
            ModelTree.apply put Code.Types.FindPreviousButton

        28 ->
            ModelTree.apply put Code.Types.FindNextButton

        29 ->
            ModelTree.apply put Code.Types.ReplaceButton

        30 ->
            ModelTree.apply put Code.Types.ReplaceAllButton

        31 ->
            ModelTree.apply put Code.Types.FindCloseButton

        32 ->
            ModelTree.apply put Code.Types.UsagesViewport

        33 ->
            ModelTree.apply put Code.Types.UsagesCloseButton

        34 ->
            ModelTree.apply put Code.Types.ProblemsViewport

        35 ->
            ModelTree.apply put Code.Types.NextProblem

        36 ->
            ModelTree.apply put Code.Types.FixButton

        37 ->
            ModelTree.apply put Code.Types.MoveTargetInput

        38 ->
            ModelTree.apply put Code.Types.RenameInput

        39 ->
            ModelTree.apply put Code.Types.MigrationTypeInput

        40 ->
            ModelTree.apply put Code.Types.NewAppButton

        41 ->
            ModelTree.apply put Code.Types.NewAppViewport

        42 ->
            ModelTree.apply put Code.Types.NewAppInput

        43 ->
            ModelTree.apply put Code.Types.NewAppCreateButton

        _ ->
            ModelTree.apply put Code.Types.NewAppCloseButton


tree_Code_Types_UsageList put value =
    ModelTree.record [ "module_", "name", "found" ] (field_Code_Types_UsageList put value)


field_Code_Types_UsageList put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | module_ = x })) value.module_

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        _ ->
            ModelTree.list tree_Code_Index_Usage (ModelTree.Put (\x -> ModelTree.apply put { value | found = x })) value.found


tree_Code_Undo_Change put value =
    case value of
        Code.Undo.Renamed _ ->
            ModelTree.variant "Renamed" 1 (args_Code_Undo_Change put value) [] (ModelTree.unchanged put value)

        Code.Undo.Moved _ ->
            ModelTree.variant "Moved" 1 (args_Code_Undo_Change put value) [] (ModelTree.unchanged put value)


args_Code_Undo_Change put value i =
    case value of
        Code.Undo.Renamed a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "module_", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | module_ = x1 })) value1.module_ ), ( "from", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | from = x1 })) value1.from ), ( "to", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | to = x1 })) value1.to ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Code.Undo.Renamed new))) a0

        Code.Undo.Moved a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "name", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | name = x1 })) value1.name ), ( "from", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | from = x1 })) value1.from ), ( "to", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | to = x1 })) value1.to ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Code.Undo.Moved new))) a0


tree_Code_Undo_Shared put value =
    ModelTree.record [ "change", "modules", "undone" ] (field_Code_Undo_Shared put value)


field_Code_Undo_Shared put value i =
    case i of
        0 ->
            tree_Code_Undo_Change (ModelTree.Put (\x -> ModelTree.apply put { value | change = x })) value.change

        1 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | modules = x })) value.modules

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | undone = x })) value.undone


tree_CodeEditor_Change put value =
    ModelTree.record [ "at", "removed", "inserted" ] (field_CodeEditor_Change put value)


field_CodeEditor_Change put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | at = x })) value.at

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | removed = x })) value.removed

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | inserted = x })) value.inserted


tree_CodeEditor_Changes put value =
    ModelTree.record [ "revision", "key", "ranges" ] (field_CodeEditor_Changes put value)


field_CodeEditor_Changes put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | revision = x })) value.revision

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | key = x })) value.key

        _ ->
            ModelTree.list (ModelTree.tuple2 ModelTree.int ModelTree.int) (ModelTree.Put (\x -> ModelTree.apply put { value | ranges = x })) value.ranges


tree_CodeEditor_History put value =
    ModelTree.record [ "text", "undoHistory", "redoHistory", "revision", "nextRevision" ] (field_CodeEditor_History put value)


field_CodeEditor_History put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text

        1 ->
            ModelTree.list tree_CodeEditor_Step (ModelTree.Put (\x -> ModelTree.apply put { value | undoHistory = x })) value.undoHistory

        2 ->
            ModelTree.list tree_CodeEditor_Step (ModelTree.Put (\x -> ModelTree.apply put { value | redoHistory = x })) value.redoHistory

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | revision = x })) value.revision

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | nextRevision = x })) value.nextRevision


tree_CodeEditor_Model put value =
    ModelTree.record [ "document", "cursorPosition", "cursorSize", "undoHistory", "redoHistory", "lastClick", "revision", "nextRevision", "savedRevision", "offset", "target", "momentum", "bottom", "goalX", "grab", "scrollbarShown", "scrollbarWidened", "changes" ] (field_CodeEditor_Model put value)


field_CodeEditor_Model put value i =
    case i of
        0 ->
            tree_CodeEditor_Document_Document (ModelTree.Put (\x -> ModelTree.apply put { value | document = x })) value.document

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | cursorPosition = x })) value.cursorPosition

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | cursorSize = x })) value.cursorSize

        3 ->
            ModelTree.list tree_CodeEditor_Step (ModelTree.Put (\x -> ModelTree.apply put { value | undoHistory = x })) value.undoHistory

        4 ->
            ModelTree.list tree_CodeEditor_Step (ModelTree.Put (\x -> ModelTree.apply put { value | redoHistory = x })) value.redoHistory

        5 ->
            ModelTree.maybe tree_TextInput_Click (ModelTree.Put (\x -> ModelTree.apply put { value | lastClick = x })) value.lastClick

        6 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | revision = x })) value.revision

        7 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | nextRevision = x })) value.nextRevision

        8 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | savedRevision = x })) value.savedRevision

        9 ->
            ModelTree.quantity ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | offset = x })) value.offset

        10 ->
            ModelTree.quantity ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | target = x })) value.target

        11 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | momentum = x })) value.momentum

        12 ->
            ModelTree.quantity ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | bottom = x })) value.bottom

        13 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | goalX = x })) value.goalX

        14 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | grab = x })) value.grab

        15 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | scrollbarShown = x })) value.scrollbarShown

        16 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | scrollbarWidened = x })) value.scrollbarWidened

        _ ->
            tree_CodeEditor_Changes (ModelTree.Put (\x -> ModelTree.apply put { value | changes = x })) value.changes


tree_CodeEditor_Selection put value =
    ModelTree.record [ "cursorPosition", "cursorSize" ] (field_CodeEditor_Selection put value)


field_CodeEditor_Selection put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | cursorPosition = x })) value.cursorPosition

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | cursorSize = x })) value.cursorSize


tree_CodeEditor_Step put value =
    ModelTree.record [ "changes", "before", "after", "revisionBefore", "revisionAfter", "time", "shared" ] (field_CodeEditor_Step put value)


field_CodeEditor_Step put value i =
    case i of
        0 ->
            ModelTree.list tree_CodeEditor_Change (ModelTree.Put (\x -> ModelTree.apply put { value | changes = x })) value.changes

        1 ->
            tree_CodeEditor_Selection (ModelTree.Put (\x -> ModelTree.apply put { value | before = x })) value.before

        2 ->
            tree_CodeEditor_Selection (ModelTree.Put (\x -> ModelTree.apply put { value | after = x })) value.after

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | revisionBefore = x })) value.revisionBefore

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | revisionAfter = x })) value.revisionAfter

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | time = x })) value.time

        _ ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | shared = x })) value.shared


tree_CodeEditor_Style put value =
    ModelTree.record [ "fontSize", "width", "lines" ] (field_CodeEditor_Style put value)


field_CodeEditor_Style put value i =
    case i of
        0 ->
            tree_Sprite_FontSize (ModelTree.Put (\x -> ModelTree.apply put { value | fontSize = x })) value.fontSize

        1 ->
            ModelTree.quantity ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | width = x })) value.width

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | lines = x })) value.lines


tree_CodeEditor_Underlines put value =
    ModelTree.record [ "revision", "regions" ] (field_CodeEditor_Underlines put value)


field_CodeEditor_Underlines put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | revision = x })) value.revision

        _ ->
            ModelTree.list (\put1 value1 -> ModelTree.fields [ ( "startLine", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | startLine = x1 })) value1.startLine ), ( "startColumn", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | startColumn = x1 })) value1.startColumn ), ( "endLine", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | endLine = x1 })) value1.endLine ), ( "endColumn", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | endColumn = x1 })) value1.endColumn ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | regions = x })) value.regions


tree_CodeEditor_Document_Chunk put value =
    ModelTree.record [ "lines", "chars", "rows", "rowsColumns", "matches" ] (field_CodeEditor_Document_Chunk put value)


field_CodeEditor_Document_Chunk put value i =
    case i of
        0 ->
            ModelTree.array tree_CodeEditor_Document_Line (ModelTree.Put (\x -> ModelTree.apply put { value | lines = x })) value.lines

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | chars = x })) value.chars

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | rows = x })) value.rows

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | rowsColumns = x })) value.rowsColumns

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | matches = x })) value.matches


tree_CodeEditor_Document_Document put value =
    ModelTree.record [ "chunks", "length", "lineCount", "search", "columns", "declarations" ] (field_CodeEditor_Document_Document put value)


field_CodeEditor_Document_Document put value i =
    case i of
        0 ->
            ModelTree.array tree_CodeEditor_Document_Chunk (ModelTree.Put (\x -> ModelTree.apply put { value | chunks = x })) value.chunks

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | length = x })) value.length

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | lineCount = x })) value.lineCount

        3 ->
            tree_CodeEditor_Document_Search (ModelTree.Put (\x -> ModelTree.apply put { value | search = x })) value.search

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | columns = x })) value.columns

        _ ->
            ModelTree.opaqueTree "CodeEditor.Declarations.Declarations (not saved)" (ModelTree.Put (\x -> ModelTree.apply put { value | declarations = x })) value.declarations


tree_CodeEditor_Document_Line put value =
    ModelTree.record [ "text", "length", "start", "matches" ] (field_CodeEditor_Document_Line put value)


field_CodeEditor_Document_Line put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | length = x })) value.length

        2 ->
            tree_ElmSyntax_State (ModelTree.Put (\x -> ModelTree.apply put { value | start = x })) value.start

        _ ->
            ModelTree.list ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | matches = x })) value.matches


tree_CodeEditor_Document_Search put value =
    ModelTree.record [ "needle", "options" ] (field_CodeEditor_Document_Search put value)


field_CodeEditor_Document_Search put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | needle = x })) value.needle

        _ ->
            tree_CodeEditor_Document_SearchOptions (ModelTree.Put (\x -> ModelTree.apply put { value | options = x })) value.options


tree_CodeEditor_Document_SearchOptions put value =
    ModelTree.record [ "matchCase", "wholeWord" ] (field_CodeEditor_Document_SearchOptions put value)


field_CodeEditor_Document_SearchOptions put value i =
    case i of
        0 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | matchCase = x })) value.matchCase

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | wholeWord = x })) value.wholeWord


tree_Coord_Coord put value =
    ModelTree.tuple2 (ModelTree.quantity ModelTree.int) (ModelTree.quantity ModelTree.int) put value


tree_Display_Connector put value =
    case value of
        Display.Connector _ ->
            ModelTree.variant "Connector" 1 (args_Display_Connector put value) [] (ModelTree.unchanged put value)


args_Display_Connector put value i =
    case value of
        Display.Connector a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Display.Connector new))) a0


tree_Display_Display put value =
    ModelTree.record [ "id", "name", "position", "size", "sizeMm", "refreshHz", "chosenScale" ] (field_Display_Display put value)


field_Display_Display put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        2 ->
            tree_Coord_Coord (ModelTree.Put (\x -> ModelTree.apply put { value | position = x })) value.position

        3 ->
            tree_Coord_Coord (ModelTree.Put (\x -> ModelTree.apply put { value | size = x })) value.size

        4 ->
            ModelTree.tuple2 ModelTree.int ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | sizeMm = x })) value.sizeMm

        5 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | refreshHz = x })) value.refreshHz

        _ ->
            ModelTree.maybe tree_Units_UiScale (ModelTree.Put (\x -> ModelTree.apply put { value | chosenScale = x })) value.chosenScale


tree_Display_Settings put value =
    ModelTree.record [ "positions", "scales" ] (field_Display_Settings put value)


field_Display_Settings put value i =
    case i of
        0 ->
            ModelTree.seqDict tree_Display_Connector tree_Coord_Coord (ModelTree.Put (\x -> ModelTree.apply put { value | positions = x })) value.positions

        _ ->
            ModelTree.seqDict tree_Display_Connector tree_Units_UiScale (ModelTree.Put (\x -> ModelTree.apply put { value | scales = x })) value.scales


tree_Doom_Controls put value =
    case value of
        Doom.ControlsClosed ->
            ModelTree.variant "ControlsClosed" 0 (args_Doom_Controls put value) names_Doom_Controls (choose_Doom_Controls put)

        Doom.ControlsOpen _ ->
            ModelTree.variant "ControlsOpen" 1 (args_Doom_Controls put value) names_Doom_Controls (choose_Doom_Controls put)


args_Doom_Controls put value i =
    case value of
        Doom.ControlsClosed ->
            ModelTree.noChild i

        Doom.ControlsOpen a0 ->
            ModelTree.maybe tree_Doom_Types_Action (ModelTree.Put (\new -> ModelTree.apply put (Doom.ControlsOpen new))) a0


names_Doom_Controls =
    [ "ControlsClosed"
    ]


choose_Doom_Controls put _ =
    ModelTree.apply put Doom.ControlsClosed


tree_Doom_Download put value =
    ModelTree.record [ "number", "name", "address", "file", "patches" ] (field_Doom_Download put value)


field_Doom_Download put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | file = x })) value.file

        _ ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | patches = x })) value.patches


tree_Doom_Game put value =
    ModelTree.record [ "name", "address", "wad", "saves", "machine", "sounds" ] (field_Doom_Game put value)


field_Doom_Game put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address

        2 ->
            ModelTree.largeData ModelTree.bytes (ModelTree.Put (\x -> ModelTree.apply put { value | wad = x })) value.wad

        3 ->
            ModelTree.dict ModelTree.int ModelTree.bytes (ModelTree.Put (\x -> ModelTree.apply put { value | saves = x })) value.saves

        4 ->
            ModelTree.opaqueTree "Doom.Machine.Machine" (ModelTree.Put (\x -> ModelTree.apply put { value | machine = x })) value.machine

        _ ->
            tree_Doom_Sounds_Sounds (ModelTree.Put (\x -> ModelTree.apply put { value | sounds = x })) value.sounds


tree_Doom_Model put value =
    ModelTree.record [ "address", "games", "playing", "settings", "bindings", "controls", "fullScreen", "fullScreenNotice", "download", "requestCount", "notice", "removing" ] (field_Doom_Model put value)


field_Doom_Model put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address

        1 ->
            ModelTree.list tree_Doom_Game (ModelTree.Put (\x -> ModelTree.apply put { value | games = x })) value.games

        2 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | playing = x })) value.playing

        3 ->
            tree_ElmDoom_Config_Settings (ModelTree.Put (\x -> ModelTree.apply put { value | settings = x })) value.settings

        4 ->
            tree_ElmDoom_Config_Bindings (ModelTree.Put (\x -> ModelTree.apply put { value | bindings = x })) value.bindings

        5 ->
            tree_Doom_Controls (ModelTree.Put (\x -> ModelTree.apply put { value | controls = x })) value.controls

        6 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | fullScreen = x })) value.fullScreen

        7 ->
            ModelTree.quantity ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | fullScreenNotice = x })) value.fullScreenNotice

        8 ->
            ModelTree.maybe tree_Doom_Download (ModelTree.Put (\x -> ModelTree.apply put { value | download = x })) value.download

        9 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | requestCount = x })) value.requestCount

        10 ->
            tree_Doom_Notice (ModelTree.Put (\x -> ModelTree.apply put { value | notice = x })) value.notice

        _ ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | removing = x })) value.removing


tree_Doom_Notice put value =
    case value of
        Doom.NoNotice ->
            ModelTree.variant "NoNotice" 0 (args_Doom_Notice put value) names_Doom_Notice (choose_Doom_Notice put)

        Doom.Problem _ ->
            ModelTree.variant "Problem" 1 (args_Doom_Notice put value) names_Doom_Notice (choose_Doom_Notice put)

        Doom.Downloaded _ ->
            ModelTree.variant "Downloaded" 1 (args_Doom_Notice put value) names_Doom_Notice (choose_Doom_Notice put)


args_Doom_Notice put value i =
    case value of
        Doom.NoNotice ->
            ModelTree.noChild i

        Doom.Problem a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Doom.Problem new))) a0

        Doom.Downloaded a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Doom.Downloaded new))) a0


names_Doom_Notice =
    [ "NoNotice"
    ]


choose_Doom_Notice put _ =
    ModelTree.apply put Doom.NoNotice


tree_Doom_Sounds_Effect put value =
    ModelTree.record [ "left", "right" ] (field_Doom_Sounds_Effect put value)


field_Doom_Sounds_Effect put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Audio.Source" (ModelTree.Put (\x -> ModelTree.apply put { value | left = x })) value.left

        _ ->
            ModelTree.opaqueTree "Audio.Source" (ModelTree.Put (\x -> ModelTree.apply put { value | right = x })) value.right


tree_Doom_Sounds_Song put value =
    ModelTree.record [ "file", "isLooping", "isPaused", "progress" ] (field_Doom_Sounds_Song put value)


field_Doom_Sounds_Song put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "AudioFile.AudioFile" (ModelTree.Put (\x -> ModelTree.apply put { value | file = x })) value.file

        1 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | isLooping = x })) value.isLooping

        2 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | isPaused = x })) value.isPaused

        _ ->
            ModelTree.opaqueTree "Doom.Sounds.Progress" (ModelTree.Put (\x -> ModelTree.apply put { value | progress = x })) value.progress


tree_Doom_Sounds_Sound put value =
    ModelTree.record [ "lump", "effect", "startAt", "volume", "separation" ] (field_Doom_Sounds_Sound put value)


field_Doom_Sounds_Sound put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | lump = x })) value.lump

        1 ->
            tree_Doom_Sounds_Effect (ModelTree.Put (\x -> ModelTree.apply put { value | effect = x })) value.effect

        2 ->
            ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | startAt = x })) value.startAt

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | volume = x })) value.volume

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | separation = x })) value.separation


tree_Doom_Sounds_Sounds put value =
    ModelTree.record [ "playing", "song", "songVolume" ] (field_Doom_Sounds_Sounds put value)


field_Doom_Sounds_Sounds put value i =
    case i of
        0 ->
            ModelTree.dict ModelTree.int tree_Doom_Sounds_Sound (ModelTree.Put (\x -> ModelTree.apply put { value | playing = x })) value.playing

        1 ->
            ModelTree.maybe tree_Doom_Sounds_Song (ModelTree.Put (\x -> ModelTree.apply put { value | song = x })) value.song

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | songVolume = x })) value.songVolume


tree_Doom_Types_Action put value =
    case value of
        Doom.Types.Forward ->
            ModelTree.variant "Forward" 0 ModelTree.noChild names_Doom_Types_Action (choose_Doom_Types_Action put)

        Doom.Types.Back ->
            ModelTree.variant "Back" 0 ModelTree.noChild names_Doom_Types_Action (choose_Doom_Types_Action put)

        Doom.Types.TurnLeft ->
            ModelTree.variant "TurnLeft" 0 ModelTree.noChild names_Doom_Types_Action (choose_Doom_Types_Action put)

        Doom.Types.TurnRight ->
            ModelTree.variant "TurnRight" 0 ModelTree.noChild names_Doom_Types_Action (choose_Doom_Types_Action put)

        Doom.Types.StrafeLeft ->
            ModelTree.variant "StrafeLeft" 0 ModelTree.noChild names_Doom_Types_Action (choose_Doom_Types_Action put)

        Doom.Types.StrafeRight ->
            ModelTree.variant "StrafeRight" 0 ModelTree.noChild names_Doom_Types_Action (choose_Doom_Types_Action put)

        Doom.Types.Fire ->
            ModelTree.variant "Fire" 0 ModelTree.noChild names_Doom_Types_Action (choose_Doom_Types_Action put)

        Doom.Types.Use ->
            ModelTree.variant "Use" 0 ModelTree.noChild names_Doom_Types_Action (choose_Doom_Types_Action put)

        Doom.Types.Run ->
            ModelTree.variant "Run" 0 ModelTree.noChild names_Doom_Types_Action (choose_Doom_Types_Action put)

        Doom.Types.StrafeOn ->
            ModelTree.variant "StrafeOn" 0 ModelTree.noChild names_Doom_Types_Action (choose_Doom_Types_Action put)

        Doom.Types.MouseFire ->
            ModelTree.variant "MouseFire" 0 ModelTree.noChild names_Doom_Types_Action (choose_Doom_Types_Action put)

        Doom.Types.MouseStrafe ->
            ModelTree.variant "MouseStrafe" 0 ModelTree.noChild names_Doom_Types_Action (choose_Doom_Types_Action put)

        Doom.Types.MouseForward ->
            ModelTree.variant "MouseForward" 0 ModelTree.noChild names_Doom_Types_Action (choose_Doom_Types_Action put)


names_Doom_Types_Action =
    [ "Forward"
    , "Back"
    , "TurnLeft"
    , "TurnRight"
    , "StrafeLeft"
    , "StrafeRight"
    , "Fire"
    , "Use"
    , "Run"
    , "StrafeOn"
    , "MouseFire"
    , "MouseStrafe"
    , "MouseForward"
    ]


choose_Doom_Types_Action put i =
    case i of
        0 ->
            ModelTree.apply put Doom.Types.Forward

        1 ->
            ModelTree.apply put Doom.Types.Back

        2 ->
            ModelTree.apply put Doom.Types.TurnLeft

        3 ->
            ModelTree.apply put Doom.Types.TurnRight

        4 ->
            ModelTree.apply put Doom.Types.StrafeLeft

        5 ->
            ModelTree.apply put Doom.Types.StrafeRight

        6 ->
            ModelTree.apply put Doom.Types.Fire

        7 ->
            ModelTree.apply put Doom.Types.Use

        8 ->
            ModelTree.apply put Doom.Types.Run

        9 ->
            ModelTree.apply put Doom.Types.StrafeOn

        10 ->
            ModelTree.apply put Doom.Types.MouseFire

        11 ->
            ModelTree.apply put Doom.Types.MouseStrafe

        _ ->
            ModelTree.apply put Doom.Types.MouseForward


tree_Doom_Types_UiId put value =
    case value of
        Doom.Types.GamesViewport ->
            ModelTree.variant "GamesViewport" 0 (args_Doom_Types_UiId put value) names_Doom_Types_UiId (choose_Doom_Types_UiId put)

        Doom.Types.PlayButton _ ->
            ModelTree.variant "PlayButton" 1 (args_Doom_Types_UiId put value) names_Doom_Types_UiId (choose_Doom_Types_UiId put)

        Doom.Types.RemoveButton _ ->
            ModelTree.variant "RemoveButton" 1 (args_Doom_Types_UiId put value) names_Doom_Types_UiId (choose_Doom_Types_UiId put)

        Doom.Types.DownloadButton _ ->
            ModelTree.variant "DownloadButton" 1 (args_Doom_Types_UiId put value) names_Doom_Types_UiId (choose_Doom_Types_UiId put)

        Doom.Types.AddressInput ->
            ModelTree.variant "AddressInput" 0 (args_Doom_Types_UiId put value) names_Doom_Types_UiId (choose_Doom_Types_UiId put)

        Doom.Types.DownloadAddressButton ->
            ModelTree.variant "DownloadAddressButton" 0 (args_Doom_Types_UiId put value) names_Doom_Types_UiId (choose_Doom_Types_UiId put)

        Doom.Types.Screen ->
            ModelTree.variant "Screen" 0 (args_Doom_Types_UiId put value) names_Doom_Types_UiId (choose_Doom_Types_UiId put)

        Doom.Types.FullScreenButton ->
            ModelTree.variant "FullScreenButton" 0 (args_Doom_Types_UiId put value) names_Doom_Types_UiId (choose_Doom_Types_UiId put)

        Doom.Types.GamesButton ->
            ModelTree.variant "GamesButton" 0 (args_Doom_Types_UiId put value) names_Doom_Types_UiId (choose_Doom_Types_UiId put)

        Doom.Types.ControlsButton ->
            ModelTree.variant "ControlsButton" 0 (args_Doom_Types_UiId put value) names_Doom_Types_UiId (choose_Doom_Types_UiId put)

        Doom.Types.ActionButton _ ->
            ModelTree.variant "ActionButton" 1 (args_Doom_Types_UiId put value) names_Doom_Types_UiId (choose_Doom_Types_UiId put)

        Doom.Types.ClassicButton ->
            ModelTree.variant "ClassicButton" 0 (args_Doom_Types_UiId put value) names_Doom_Types_UiId (choose_Doom_Types_UiId put)

        Doom.Types.ModernButton ->
            ModelTree.variant "ModernButton" 0 (args_Doom_Types_UiId put value) names_Doom_Types_UiId (choose_Doom_Types_UiId put)

        Doom.Types.Link ->
            ModelTree.variant "Link" 0 (args_Doom_Types_UiId put value) names_Doom_Types_UiId (choose_Doom_Types_UiId put)


args_Doom_Types_UiId put value i =
    case value of
        Doom.Types.GamesViewport ->
            ModelTree.noChild i

        Doom.Types.PlayButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Doom.Types.PlayButton new))) a0

        Doom.Types.RemoveButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Doom.Types.RemoveButton new))) a0

        Doom.Types.DownloadButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Doom.Types.DownloadButton new))) a0

        Doom.Types.AddressInput ->
            ModelTree.noChild i

        Doom.Types.DownloadAddressButton ->
            ModelTree.noChild i

        Doom.Types.Screen ->
            ModelTree.noChild i

        Doom.Types.FullScreenButton ->
            ModelTree.noChild i

        Doom.Types.GamesButton ->
            ModelTree.noChild i

        Doom.Types.ControlsButton ->
            ModelTree.noChild i

        Doom.Types.ActionButton a0 ->
            tree_Doom_Types_Action (ModelTree.Put (\new -> ModelTree.apply put (Doom.Types.ActionButton new))) a0

        Doom.Types.ClassicButton ->
            ModelTree.noChild i

        Doom.Types.ModernButton ->
            ModelTree.noChild i

        Doom.Types.Link ->
            ModelTree.noChild i


names_Doom_Types_UiId =
    [ "GamesViewport"
    , "AddressInput"
    , "DownloadAddressButton"
    , "Screen"
    , "FullScreenButton"
    , "GamesButton"
    , "ControlsButton"
    , "ClassicButton"
    , "ModernButton"
    , "Link"
    ]


choose_Doom_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Doom.Types.GamesViewport

        1 ->
            ModelTree.apply put Doom.Types.AddressInput

        2 ->
            ModelTree.apply put Doom.Types.DownloadAddressButton

        3 ->
            ModelTree.apply put Doom.Types.Screen

        4 ->
            ModelTree.apply put Doom.Types.FullScreenButton

        5 ->
            ModelTree.apply put Doom.Types.GamesButton

        6 ->
            ModelTree.apply put Doom.Types.ControlsButton

        7 ->
            ModelTree.apply put Doom.Types.ClassicButton

        8 ->
            ModelTree.apply put Doom.Types.ModernButton

        _ ->
            ModelTree.apply put Doom.Types.Link


tree_Doom_Wads_Packed put value =
    ModelTree.record [ "download", "file", "patches" ] (field_Doom_Wads_Packed put value)


field_Doom_Wads_Packed put value i =
    case i of
        0 ->
            ModelTree.largeData ModelTree.bytes (ModelTree.Put (\x -> ModelTree.apply put { value | download = x })) value.download

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | file = x })) value.file

        _ ->
            ModelTree.maybe (ModelTree.largeData ModelTree.bytes) (ModelTree.Put (\x -> ModelTree.apply put { value | patches = x })) value.patches


tree_Drawing_Saved put value =
    ModelTree.record [ "name", "file", "key", "width", "height" ] (field_Drawing_Saved put value)


field_Drawing_Saved put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        1 ->
            ModelTree.largeData ModelTree.bytes (ModelTree.Put (\x -> ModelTree.apply put { value | file = x })) value.file

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | key = x })) value.key

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | width = x })) value.width

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | height = x })) value.height


tree_Editor_Model put value =
    ModelTree.record [ "preview", "formatting", "files", "file", "savedText", "list", "question", "deleting" ] (field_Editor_Model put value)


field_Editor_Model put value i =
    case i of
        0 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | preview = x })) value.preview

        1 ->
            tree_Editor_Types_Formatting (ModelTree.Put (\x -> ModelTree.apply put { value | formatting = x })) value.formatting

        2 ->
            ModelTree.list tree_Editor_Types_TextFile (ModelTree.Put (\x -> ModelTree.apply put { value | files = x })) value.files

        3 ->
            ModelTree.maybe tree_Editor_Types_FileName (ModelTree.Put (\x -> ModelTree.apply put { value | file = x })) value.file

        4 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | savedText = x })) value.savedText

        5 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | list = x })) value.list

        6 ->
            ModelTree.maybe (ModelTree.opaqueTree "Editor.Question") (ModelTree.Put (\x -> ModelTree.apply put { value | question = x })) value.question

        _ ->
            ModelTree.maybe tree_Editor_Types_FileName (ModelTree.Put (\x -> ModelTree.apply put { value | deleting = x })) value.deleting


tree_Editor_Types_FileName put value =
    case value of
        Editor.Types.FileName _ ->
            ModelTree.variant "FileName" 1 (args_Editor_Types_FileName put value) [] (ModelTree.unchanged put value)


args_Editor_Types_FileName put value i =
    case value of
        Editor.Types.FileName a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Editor.Types.FileName new))) a0


tree_Editor_Types_Formatting put value =
    case value of
        Editor.Types.Plain ->
            ModelTree.variant "Plain" 0 ModelTree.noChild names_Editor_Types_Formatting (choose_Editor_Types_Formatting put)

        Editor.Types.Rich ->
            ModelTree.variant "Rich" 0 ModelTree.noChild names_Editor_Types_Formatting (choose_Editor_Types_Formatting put)


names_Editor_Types_Formatting =
    [ "Plain"
    , "Rich"
    ]


choose_Editor_Types_Formatting put i =
    case i of
        0 ->
            ModelTree.apply put Editor.Types.Plain

        _ ->
            ModelTree.apply put Editor.Types.Rich


tree_Editor_Types_TextFile put value =
    ModelTree.record [ "name", "text" ] (field_Editor_Types_TextFile put value)


field_Editor_Types_TextFile put value i =
    case i of
        0 ->
            tree_Editor_Types_FileName (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text


tree_Editor_Types_UiId put value =
    case value of
        Editor.Types.Input ->
            ModelTree.variant "Input" 0 (args_Editor_Types_UiId put value) names_Editor_Types_UiId (choose_Editor_Types_UiId put)

        Editor.Types.AroundText ->
            ModelTree.variant "AroundText" 0 (args_Editor_Types_UiId put value) names_Editor_Types_UiId (choose_Editor_Types_UiId put)

        Editor.Types.FormattingButton _ ->
            ModelTree.variant "FormattingButton" 1 (args_Editor_Types_UiId put value) names_Editor_Types_UiId (choose_Editor_Types_UiId put)

        Editor.Types.PreviewButton ->
            ModelTree.variant "PreviewButton" 0 (args_Editor_Types_UiId put value) names_Editor_Types_UiId (choose_Editor_Types_UiId put)

        Editor.Types.Preview ->
            ModelTree.variant "Preview" 0 (args_Editor_Types_UiId put value) names_Editor_Types_UiId (choose_Editor_Types_UiId put)

        Editor.Types.PreviewText ->
            ModelTree.variant "PreviewText" 0 (args_Editor_Types_UiId put value) names_Editor_Types_UiId (choose_Editor_Types_UiId put)

        Editor.Types.NameInput ->
            ModelTree.variant "NameInput" 0 (args_Editor_Types_UiId put value) names_Editor_Types_UiId (choose_Editor_Types_UiId put)

        Editor.Types.SaveButton ->
            ModelTree.variant "SaveButton" 0 (args_Editor_Types_UiId put value) names_Editor_Types_UiId (choose_Editor_Types_UiId put)

        Editor.Types.LoadButton ->
            ModelTree.variant "LoadButton" 0 (args_Editor_Types_UiId put value) names_Editor_Types_UiId (choose_Editor_Types_UiId put)

        Editor.Types.NewButton ->
            ModelTree.variant "NewButton" 0 (args_Editor_Types_UiId put value) names_Editor_Types_UiId (choose_Editor_Types_UiId put)

        Editor.Types.FilesViewport ->
            ModelTree.variant "FilesViewport" 0 (args_Editor_Types_UiId put value) names_Editor_Types_UiId (choose_Editor_Types_UiId put)

        Editor.Types.FileButton _ ->
            ModelTree.variant "FileButton" 1 (args_Editor_Types_UiId put value) names_Editor_Types_UiId (choose_Editor_Types_UiId put)

        Editor.Types.DeleteButton _ ->
            ModelTree.variant "DeleteButton" 1 (args_Editor_Types_UiId put value) names_Editor_Types_UiId (choose_Editor_Types_UiId put)

        Editor.Types.SaveChangesButton ->
            ModelTree.variant "SaveChangesButton" 0 (args_Editor_Types_UiId put value) names_Editor_Types_UiId (choose_Editor_Types_UiId put)

        Editor.Types.DiscardButton ->
            ModelTree.variant "DiscardButton" 0 (args_Editor_Types_UiId put value) names_Editor_Types_UiId (choose_Editor_Types_UiId put)

        Editor.Types.ReplaceButton ->
            ModelTree.variant "ReplaceButton" 0 (args_Editor_Types_UiId put value) names_Editor_Types_UiId (choose_Editor_Types_UiId put)

        Editor.Types.CancelButton ->
            ModelTree.variant "CancelButton" 0 (args_Editor_Types_UiId put value) names_Editor_Types_UiId (choose_Editor_Types_UiId put)


args_Editor_Types_UiId put value i =
    case value of
        Editor.Types.Input ->
            ModelTree.noChild i

        Editor.Types.AroundText ->
            ModelTree.noChild i

        Editor.Types.FormattingButton a0 ->
            tree_Editor_Types_Formatting (ModelTree.Put (\new -> ModelTree.apply put (Editor.Types.FormattingButton new))) a0

        Editor.Types.PreviewButton ->
            ModelTree.noChild i

        Editor.Types.Preview ->
            ModelTree.noChild i

        Editor.Types.PreviewText ->
            ModelTree.noChild i

        Editor.Types.NameInput ->
            ModelTree.noChild i

        Editor.Types.SaveButton ->
            ModelTree.noChild i

        Editor.Types.LoadButton ->
            ModelTree.noChild i

        Editor.Types.NewButton ->
            ModelTree.noChild i

        Editor.Types.FilesViewport ->
            ModelTree.noChild i

        Editor.Types.FileButton a0 ->
            tree_Editor_Types_FileName (ModelTree.Put (\new -> ModelTree.apply put (Editor.Types.FileButton new))) a0

        Editor.Types.DeleteButton a0 ->
            tree_Editor_Types_FileName (ModelTree.Put (\new -> ModelTree.apply put (Editor.Types.DeleteButton new))) a0

        Editor.Types.SaveChangesButton ->
            ModelTree.noChild i

        Editor.Types.DiscardButton ->
            ModelTree.noChild i

        Editor.Types.ReplaceButton ->
            ModelTree.noChild i

        Editor.Types.CancelButton ->
            ModelTree.noChild i


names_Editor_Types_UiId =
    [ "Input"
    , "AroundText"
    , "PreviewButton"
    , "Preview"
    , "PreviewText"
    , "NameInput"
    , "SaveButton"
    , "LoadButton"
    , "NewButton"
    , "FilesViewport"
    , "SaveChangesButton"
    , "DiscardButton"
    , "ReplaceButton"
    , "CancelButton"
    ]


choose_Editor_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Editor.Types.Input

        1 ->
            ModelTree.apply put Editor.Types.AroundText

        2 ->
            ModelTree.apply put Editor.Types.PreviewButton

        3 ->
            ModelTree.apply put Editor.Types.Preview

        4 ->
            ModelTree.apply put Editor.Types.PreviewText

        5 ->
            ModelTree.apply put Editor.Types.NameInput

        6 ->
            ModelTree.apply put Editor.Types.SaveButton

        7 ->
            ModelTree.apply put Editor.Types.LoadButton

        8 ->
            ModelTree.apply put Editor.Types.NewButton

        9 ->
            ModelTree.apply put Editor.Types.FilesViewport

        10 ->
            ModelTree.apply put Editor.Types.SaveChangesButton

        11 ->
            ModelTree.apply put Editor.Types.DiscardButton

        12 ->
            ModelTree.apply put Editor.Types.ReplaceButton

        _ ->
            ModelTree.apply put Editor.Types.CancelButton


tree_Effect_HttpError put value =
    case value of
        Effect.BadUrl _ ->
            ModelTree.variant "BadUrl" 1 (args_Effect_HttpError put value) names_Effect_HttpError (choose_Effect_HttpError put)

        Effect.Timeout ->
            ModelTree.variant "Timeout" 0 (args_Effect_HttpError put value) names_Effect_HttpError (choose_Effect_HttpError put)

        Effect.NetworkError _ ->
            ModelTree.variant "NetworkError" 1 (args_Effect_HttpError put value) names_Effect_HttpError (choose_Effect_HttpError put)

        Effect.Interrupted ->
            ModelTree.variant "Interrupted" 0 (args_Effect_HttpError put value) names_Effect_HttpError (choose_Effect_HttpError put)

        Effect.BadBody _ ->
            ModelTree.variant "BadBody" 1 (args_Effect_HttpError put value) names_Effect_HttpError (choose_Effect_HttpError put)

        Effect.FailedToDecodeBody _ ->
            ModelTree.variant "FailedToDecodeBody" 1 (args_Effect_HttpError put value) names_Effect_HttpError (choose_Effect_HttpError put)


args_Effect_HttpError put value i =
    case value of
        Effect.BadUrl a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Effect.BadUrl new))) a0

        Effect.Timeout ->
            ModelTree.noChild i

        Effect.NetworkError a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Effect.NetworkError new))) a0

        Effect.Interrupted ->
            ModelTree.noChild i

        Effect.BadBody a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "status", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | status = x1 })) value1.status ), ( "body", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | body = x1 })) value1.body ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Effect.BadBody new))) a0

        Effect.FailedToDecodeBody a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Effect.FailedToDecodeBody new))) a0


names_Effect_HttpError =
    [ "Timeout"
    , "Interrupted"
    ]


choose_Effect_HttpError put i =
    case i of
        0 ->
            ModelTree.apply put Effect.Timeout

        _ ->
            ModelTree.apply put Effect.Interrupted


tree_Effect_TlsId put value =
    case value of
        Effect.TlsId _ ->
            ModelTree.variant "TlsId" 1 (args_Effect_TlsId put value) [] (ModelTree.unchanged put value)


args_Effect_TlsId put value i =
    case value of
        Effect.TlsId a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Effect.TlsId new))) a0


tree_ElmDoom_Config_Bindings put value =
    ModelTree.record [ "right", "left", "up", "down", "strafeLeft", "strafeRight", "fire", "use", "strafe", "speed", "mouseFire", "mouseStrafe", "mouseForward" ] (field_ElmDoom_Config_Bindings put value)


field_ElmDoom_Config_Bindings put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | right = x })) value.right

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | left = x })) value.left

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | up = x })) value.up

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | down = x })) value.down

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | strafeLeft = x })) value.strafeLeft

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | strafeRight = x })) value.strafeRight

        6 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | fire = x })) value.fire

        7 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | use = x })) value.use

        8 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | strafe = x })) value.strafe

        9 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | speed = x })) value.speed

        10 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | mouseFire = x })) value.mouseFire

        11 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | mouseStrafe = x })) value.mouseStrafe

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | mouseForward = x })) value.mouseForward


tree_ElmDoom_Config_Settings put value =
    ModelTree.record [ "mouseSensitivity", "showMessages", "detailLevel", "screenblocks", "sfxVolume", "musicVolume", "usegamma" ] (field_ElmDoom_Config_Settings put value)


field_ElmDoom_Config_Settings put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | mouseSensitivity = x })) value.mouseSensitivity

        1 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | showMessages = x })) value.showMessages

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | detailLevel = x })) value.detailLevel

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | screenblocks = x })) value.screenblocks

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | sfxVolume = x })) value.sfxVolume

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | musicVolume = x })) value.musicVolume

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | usegamma = x })) value.usegamma


tree_ElmSyntax_State put value =
    case value of
        ElmSyntax.Normal ->
            ModelTree.variant "Normal" 0 (args_ElmSyntax_State put value) names_ElmSyntax_State (choose_ElmSyntax_State put)

        ElmSyntax.InComment _ ->
            ModelTree.variant "InComment" 1 (args_ElmSyntax_State put value) names_ElmSyntax_State (choose_ElmSyntax_State put)

        ElmSyntax.InMultilineString ->
            ModelTree.variant "InMultilineString" 0 (args_ElmSyntax_State put value) names_ElmSyntax_State (choose_ElmSyntax_State put)


args_ElmSyntax_State put value i =
    case value of
        ElmSyntax.Normal ->
            ModelTree.noChild i

        ElmSyntax.InComment a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (ElmSyntax.InComment new))) a0

        ElmSyntax.InMultilineString ->
            ModelTree.noChild i


names_ElmSyntax_State =
    [ "Normal"
    , "InMultilineString"
    ]


choose_ElmSyntax_State put i =
    case i of
        0 ->
            ModelTree.apply put ElmSyntax.Normal

        _ ->
            ModelTree.apply put ElmSyntax.InMultilineString


tree_Elmboy_APU put value =
    ModelTree.record [ "channel1", "channel2", "channel3", "channel4", "sampleBuffer", "cycleAccumulator", "frameSequencerCounter", "frameSequence", "enabled", "powerOn", "leftVolume", "rightVolume", "vinLeftEnable", "vinRightEnable", "enabledChannels" ] (field_Elmboy_APU put value)


field_Elmboy_APU put value i =
    case i of
        0 ->
            tree_Elmboy_PulseChannel (ModelTree.Put (\x -> ModelTree.apply put { value | channel1 = x })) value.channel1

        1 ->
            tree_Elmboy_PulseChannel (ModelTree.Put (\x -> ModelTree.apply put { value | channel2 = x })) value.channel2

        2 ->
            tree_Elmboy_WaveChannel (ModelTree.Put (\x -> ModelTree.apply put { value | channel3 = x })) value.channel3

        3 ->
            tree_Elmboy_NoiseChannel (ModelTree.Put (\x -> ModelTree.apply put { value | channel4 = x })) value.channel4

        4 ->
            ModelTree.list (ModelTree.tuple2 ModelTree.float ModelTree.float) (ModelTree.Put (\x -> ModelTree.apply put { value | sampleBuffer = x })) value.sampleBuffer

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | cycleAccumulator = x })) value.cycleAccumulator

        6 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | frameSequencerCounter = x })) value.frameSequencerCounter

        7 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | frameSequence = x })) value.frameSequence

        8 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | enabled = x })) value.enabled

        9 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | powerOn = x })) value.powerOn

        10 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | leftVolume = x })) value.leftVolume

        11 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | rightVolume = x })) value.rightVolume

        12 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | vinLeftEnable = x })) value.vinLeftEnable

        13 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | vinRightEnable = x })) value.vinRightEnable

        _ ->
            (\put1 value1 -> ModelTree.fields [ ( "channel1Left", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | channel1Left = x1 })) value1.channel1Left ), ( "channel2Left", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | channel2Left = x1 })) value1.channel2Left ), ( "channel3Left", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | channel3Left = x1 })) value1.channel3Left ), ( "channel4Left", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | channel4Left = x1 })) value1.channel4Left ), ( "channel1Right", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | channel1Right = x1 })) value1.channel1Right ), ( "channel2Right", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | channel2Right = x1 })) value1.channel2Right ), ( "channel3Right", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | channel3Right = x1 })) value1.channel3Right ), ( "channel4Right", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | channel4Right = x1 })) value1.channel4Right ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | enabledChannels = x })) value.enabledChannels


tree_Elmboy_CPU put value =
    ModelTree.record [ "af", "bc", "de", "hl", "pc", "sp", "halted", "interruptFlag", "interruptEnable", "interruptMasterEnable" ] (field_Elmboy_CPU put value)


field_Elmboy_CPU put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | af = x })) value.af

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | bc = x })) value.bc

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | de = x })) value.de

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | hl = x })) value.hl

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | pc = x })) value.pc

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | sp = x })) value.sp

        6 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | halted = x })) value.halted

        7 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | interruptFlag = x })) value.interruptFlag

        8 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | interruptEnable = x })) value.interruptEnable

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | interruptMasterEnable = x })) value.interruptMasterEnable


tree_Elmboy_Cartridge put value =
    ModelTree.record [ "bytes", "ram", "selectedRomBank", "selectedRamBank", "ramEnabled", "mbc1BankingMode", "memoryBankController" ] (field_Elmboy_Cartridge put value)


field_Elmboy_Cartridge put value i =
    case i of
        0 ->
            ModelTree.array ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | bytes = x })) value.bytes

        1 ->
            ModelTree.opaqueTree "Elmboy.RAM" (ModelTree.Put (\x -> ModelTree.apply put { value | ram = x })) value.ram

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | selectedRomBank = x })) value.selectedRomBank

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | selectedRamBank = x })) value.selectedRamBank

        4 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | ramEnabled = x })) value.ramEnabled

        5 ->
            ModelTree.opaqueTree "Elmboy.MBC1BankingMode" (ModelTree.Put (\x -> ModelTree.apply put { value | mbc1BankingMode = x })) value.mbc1BankingMode

        _ ->
            ModelTree.opaqueTree "Elmboy.MemoryBankController" (ModelTree.Put (\x -> ModelTree.apply put { value | memoryBankController = x })) value.memoryBankController


tree_Elmboy_GameBoy put value =
    ModelTree.record [ "cpu", "ppu", "timer", "apu", "workRamBank0", "workRamBank1", "hram", "bootRomDisabled", "cartridge", "joypad", "lastInstructionCycles", "unappliedCycles", "cyclesToNextEvent" ] (field_Elmboy_GameBoy put value)


field_Elmboy_GameBoy put value i =
    case i of
        0 ->
            tree_Elmboy_CPU (ModelTree.Put (\x -> ModelTree.apply put { value | cpu = x })) value.cpu

        1 ->
            tree_Elmboy_PPU (ModelTree.Put (\x -> ModelTree.apply put { value | ppu = x })) value.ppu

        2 ->
            tree_Elmboy_Timer (ModelTree.Put (\x -> ModelTree.apply put { value | timer = x })) value.timer

        3 ->
            tree_Elmboy_APU (ModelTree.Put (\x -> ModelTree.apply put { value | apu = x })) value.apu

        4 ->
            ModelTree.opaqueTree "Elmboy.RAM" (ModelTree.Put (\x -> ModelTree.apply put { value | workRamBank0 = x })) value.workRamBank0

        5 ->
            ModelTree.opaqueTree "Elmboy.RAM" (ModelTree.Put (\x -> ModelTree.apply put { value | workRamBank1 = x })) value.workRamBank1

        6 ->
            ModelTree.opaqueTree "Elmboy.RAM" (ModelTree.Put (\x -> ModelTree.apply put { value | hram = x })) value.hram

        7 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | bootRomDisabled = x })) value.bootRomDisabled

        8 ->
            tree_Elmboy_Cartridge (ModelTree.Put (\x -> ModelTree.apply put { value | cartridge = x })) value.cartridge

        9 ->
            tree_Elmboy_Joypad (ModelTree.Put (\x -> ModelTree.apply put { value | joypad = x })) value.joypad

        10 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | lastInstructionCycles = x })) value.lastInstructionCycles

        11 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | unappliedCycles = x })) value.unappliedCycles

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | cyclesToNextEvent = x })) value.cyclesToNextEvent


tree_Elmboy_Joypad put value =
    ModelTree.record [ "selectDirectionKeys", "selectButtonKeys", "upPressed", "downPressed", "leftPressed", "rightPressed", "aPressed", "bPressed", "startPressed", "selectPressed", "triggeredInterrupt" ] (field_Elmboy_Joypad put value)


field_Elmboy_Joypad put value i =
    case i of
        0 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | selectDirectionKeys = x })) value.selectDirectionKeys

        1 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | selectButtonKeys = x })) value.selectButtonKeys

        2 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | upPressed = x })) value.upPressed

        3 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | downPressed = x })) value.downPressed

        4 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | leftPressed = x })) value.leftPressed

        5 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | rightPressed = x })) value.rightPressed

        6 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | aPressed = x })) value.aPressed

        7 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | bPressed = x })) value.bPressed

        8 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | startPressed = x })) value.startPressed

        9 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | selectPressed = x })) value.selectPressed

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | triggeredInterrupt = x })) value.triggeredInterrupt


tree_Elmboy_NoiseChannel put value =
    ModelTree.record [ "bits", "width", "clockShift", "divisor", "timerCounter", "enabled", "volume", "lastShiftRegisterOutput", "envelopeStartingVolume", "envelopeAdd", "envelopePeriod", "envelopeCounter", "lengthCounter", "lengthEnabled" ] (field_Elmboy_NoiseChannel put value)


field_Elmboy_NoiseChannel put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | bits = x })) value.bits

        1 ->
            ModelTree.opaqueTree "Elmboy.WidthMode" (ModelTree.Put (\x -> ModelTree.apply put { value | width = x })) value.width

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | clockShift = x })) value.clockShift

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | divisor = x })) value.divisor

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | timerCounter = x })) value.timerCounter

        5 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | enabled = x })) value.enabled

        6 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | volume = x })) value.volume

        7 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | lastShiftRegisterOutput = x })) value.lastShiftRegisterOutput

        8 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | envelopeStartingVolume = x })) value.envelopeStartingVolume

        9 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | envelopeAdd = x })) value.envelopeAdd

        10 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | envelopePeriod = x })) value.envelopePeriod

        11 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | envelopeCounter = x })) value.envelopeCounter

        12 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | lengthCounter = x })) value.lengthCounter

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | lengthEnabled = x })) value.lengthEnabled


tree_Elmboy_PPU put value =
    ModelTree.record [ "mode", "vram", "line", "lineCompare", "scrollX", "scrollY", "windowX", "windowY", "lcdc", "sprites", "screen", "lastCompleteFrame", "cyclesSinceLastCompleteFrame", "backgroundPalette", "objectPalette0", "objectPalette1", "triggeredInterrupt", "lcdStatus", "omitFrame" ] (field_Elmboy_PPU put value)


field_Elmboy_PPU put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Elmboy.Mode" (ModelTree.Put (\x -> ModelTree.apply put { value | mode = x })) value.mode

        1 ->
            ModelTree.opaqueTree "Elmboy.RAM" (ModelTree.Put (\x -> ModelTree.apply put { value | vram = x })) value.vram

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | line = x })) value.line

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | lineCompare = x })) value.lineCompare

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | scrollX = x })) value.scrollX

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | scrollY = x })) value.scrollY

        6 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | windowX = x })) value.windowX

        7 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | windowY = x })) value.windowY

        8 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | lcdc = x })) value.lcdc

        9 ->
            ModelTree.array tree_Elmboy_Sprite (ModelTree.Put (\x -> ModelTree.apply put { value | sprites = x })) value.sprites

        10 ->
            ModelTree.opaqueTree "Elmboy.GameBoyScreen" (ModelTree.Put (\x -> ModelTree.apply put { value | screen = x })) value.screen

        11 ->
            ModelTree.maybe (ModelTree.opaqueTree "Elmboy.GameBoyScreen") (ModelTree.Put (\x -> ModelTree.apply put { value | lastCompleteFrame = x })) value.lastCompleteFrame

        12 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | cyclesSinceLastCompleteFrame = x })) value.cyclesSinceLastCompleteFrame

        13 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | backgroundPalette = x })) value.backgroundPalette

        14 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | objectPalette0 = x })) value.objectPalette0

        15 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | objectPalette1 = x })) value.objectPalette1

        16 ->
            ModelTree.opaqueTree "Elmboy.PPUInterrupt" (ModelTree.Put (\x -> ModelTree.apply put { value | triggeredInterrupt = x })) value.triggeredInterrupt

        17 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | lcdStatus = x })) value.lcdStatus

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | omitFrame = x })) value.omitFrame


tree_Elmboy_PulseChannel put value =
    ModelTree.record [ "dutyCycle", "wavePosition", "volume", "enabled", "frequency", "timerValue", "sweepPeriod", "sweepNegate", "sweepShift", "sweepShadowFrequency", "sweepCounter", "sweepEnabled", "envelopeStartingVolume", "envelopeAdd", "envelopePeriod", "envelopeCounter", "lengthCounter", "lengthEnabled" ] (field_Elmboy_PulseChannel put value)


field_Elmboy_PulseChannel put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Elmboy.DutyCycle" (ModelTree.Put (\x -> ModelTree.apply put { value | dutyCycle = x })) value.dutyCycle

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | wavePosition = x })) value.wavePosition

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | volume = x })) value.volume

        3 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | enabled = x })) value.enabled

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | frequency = x })) value.frequency

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | timerValue = x })) value.timerValue

        6 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | sweepPeriod = x })) value.sweepPeriod

        7 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | sweepNegate = x })) value.sweepNegate

        8 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | sweepShift = x })) value.sweepShift

        9 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | sweepShadowFrequency = x })) value.sweepShadowFrequency

        10 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | sweepCounter = x })) value.sweepCounter

        11 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | sweepEnabled = x })) value.sweepEnabled

        12 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | envelopeStartingVolume = x })) value.envelopeStartingVolume

        13 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | envelopeAdd = x })) value.envelopeAdd

        14 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | envelopePeriod = x })) value.envelopePeriod

        15 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | envelopeCounter = x })) value.envelopeCounter

        16 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | lengthCounter = x })) value.lengthCounter

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | lengthEnabled = x })) value.lengthEnabled


tree_Elmboy_Sprite put value =
    ModelTree.record [ "y", "x", "tileId", "flags" ] (field_Elmboy_Sprite put value)


field_Elmboy_Sprite put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | y = x })) value.y

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | x = x })) value.x

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | tileId = x })) value.tileId

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | flags = x })) value.flags


tree_Elmboy_Timer put value =
    ModelTree.record [ "divider", "tac", "tima", "tma", "triggeredInterrupt" ] (field_Elmboy_Timer put value)


field_Elmboy_Timer put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | divider = x })) value.divider

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | tac = x })) value.tac

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | tima = x })) value.tima

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | tma = x })) value.tma

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | triggeredInterrupt = x })) value.triggeredInterrupt


tree_Elmboy_WaveChannel put value =
    ModelTree.record [ "waveRam", "frequency", "wavePosition", "timerValue", "dacPower", "enabled", "volume", "lengthCounter", "lengthEnabled" ] (field_Elmboy_WaveChannel put value)


field_Elmboy_WaveChannel put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Elmboy.RAM" (ModelTree.Put (\x -> ModelTree.apply put { value | waveRam = x })) value.waveRam

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | frequency = x })) value.frequency

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | wavePosition = x })) value.wavePosition

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | timerValue = x })) value.timerValue

        4 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | dacPower = x })) value.dacPower

        5 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | enabled = x })) value.enabled

        6 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | volume = x })) value.volume

        7 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | lengthCounter = x })) value.lengthCounter

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | lengthEnabled = x })) value.lengthEnabled


tree_Email_Account put value =
    ModelTree.record [ "server", "address", "password" ] (field_Email_Account put value)


field_Email_Account put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | server = x })) value.server

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | password = x })) value.password


tree_Email_Job put value =
    case value of
        Email.ListInbox ->
            ModelTree.variant "ListInbox" 0 (args_Email_Job put value) names_Email_Job (choose_Email_Job put)

        Email.ListOlder ->
            ModelTree.variant "ListOlder" 0 (args_Email_Job put value) names_Email_Job (choose_Email_Job put)

        Email.ReadMessage _ ->
            ModelTree.variant "ReadMessage" 1 (args_Email_Job put value) names_Email_Job (choose_Email_Job put)


args_Email_Job put value i =
    case value of
        Email.ListInbox ->
            ModelTree.noChild i

        Email.ListOlder ->
            ModelTree.noChild i

        Email.ReadMessage a0 ->
            ModelTree.opaqueTree "Email.Uid.Uid" (ModelTree.Put (\new -> ModelTree.apply put (Email.ReadMessage new))) a0


names_Email_Job =
    [ "ListInbox"
    , "ListOlder"
    ]


choose_Email_Job put i =
    case i of
        0 ->
            ModelTree.apply put Email.ListInbox

        _ ->
            ModelTree.apply put Email.ListOlder


tree_Email_Message put value =
    ModelTree.record [ "blocks", "pictures", "attachments" ] (field_Email_Message put value)


field_Email_Message put value i =
    case i of
        0 ->
            ModelTree.list tree_WebViewer_Types_Block (ModelTree.Put (\x -> ModelTree.apply put { value | blocks = x })) value.blocks

        1 ->
            ModelTree.array ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | pictures = x })) value.pictures

        _ ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | attachments = x })) value.attachments


tree_Email_Model put value =
    ModelTree.record [ "account", "inbox", "total", "read", "page", "session", "sessionCount", "listDue", "error" ] (field_Email_Model put value)


field_Email_Model put value i =
    case i of
        0 ->
            ModelTree.maybe tree_Email_Account (ModelTree.Put (\x -> ModelTree.apply put { value | account = x })) value.account

        1 ->
            ModelTree.list tree_Email_Summary (ModelTree.Put (\x -> ModelTree.apply put { value | inbox = x })) value.inbox

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | total = x })) value.total

        3 ->
            ModelTree.seqDict (ModelTree.opaqueTree "Email.Uid.Uid") tree_Email_Message (ModelTree.Put (\x -> ModelTree.apply put { value | read = x })) value.read

        4 ->
            tree_Email_Page (ModelTree.Put (\x -> ModelTree.apply put { value | page = x })) value.page

        5 ->
            ModelTree.maybe tree_Email_Session (ModelTree.Put (\x -> ModelTree.apply put { value | session = x })) value.session

        6 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | sessionCount = x })) value.sessionCount

        7 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | listDue = x })) value.listDue

        _ ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | error = x })) value.error


tree_Email_Page put value =
    case value of
        Email.InboxPage ->
            ModelTree.variant "InboxPage" 0 (args_Email_Page put value) names_Email_Page (choose_Email_Page put)

        Email.MessagePage _ ->
            ModelTree.variant "MessagePage" 1 (args_Email_Page put value) names_Email_Page (choose_Email_Page put)


args_Email_Page put value i =
    case value of
        Email.InboxPage ->
            ModelTree.noChild i

        Email.MessagePage a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "uid", \() -> ModelTree.opaqueTree "Email.Uid.Uid" (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | uid = x1 })) value1.uid ), ( "failed", \() -> ModelTree.maybe ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | failed = x1 })) value1.failed ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Email.MessagePage new))) a0


names_Email_Page =
    [ "InboxPage"
    ]


choose_Email_Page put _ =
    ModelTree.apply put Email.InboxPage


tree_Email_Session put value =
    ModelTree.record [ "id", "job", "stage", "buffer", "exists", "results", "startedAt" ] (field_Email_Session put value)


field_Email_Session put value i =
    case i of
        0 ->
            tree_Effect_TlsId (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            tree_Email_Job (ModelTree.Put (\x -> ModelTree.apply put { value | job = x })) value.job

        2 ->
            tree_Email_Stage (ModelTree.Put (\x -> ModelTree.apply put { value | stage = x })) value.stage

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | buffer = x })) value.buffer

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | exists = x })) value.exists

        5 ->
            ModelTree.list tree_Email_Imap_Fetched (ModelTree.Put (\x -> ModelTree.apply put { value | results = x })) value.results

        _ ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | startedAt = x })) value.startedAt


tree_Email_Stage put value =
    case value of
        Email.Connecting ->
            ModelTree.variant "Connecting" 0 ModelTree.noChild names_Email_Stage (choose_Email_Stage put)

        Email.WaitingForGreeting ->
            ModelTree.variant "WaitingForGreeting" 0 ModelTree.noChild names_Email_Stage (choose_Email_Stage put)

        Email.LoggingIn ->
            ModelTree.variant "LoggingIn" 0 ModelTree.noChild names_Email_Stage (choose_Email_Stage put)

        Email.Selecting ->
            ModelTree.variant "Selecting" 0 ModelTree.noChild names_Email_Stage (choose_Email_Stage put)

        Email.Fetching ->
            ModelTree.variant "Fetching" 0 ModelTree.noChild names_Email_Stage (choose_Email_Stage put)


names_Email_Stage =
    [ "Connecting"
    , "WaitingForGreeting"
    , "LoggingIn"
    , "Selecting"
    , "Fetching"
    ]


choose_Email_Stage put i =
    case i of
        0 ->
            ModelTree.apply put Email.Connecting

        1 ->
            ModelTree.apply put Email.WaitingForGreeting

        2 ->
            ModelTree.apply put Email.LoggingIn

        3 ->
            ModelTree.apply put Email.Selecting

        _ ->
            ModelTree.apply put Email.Fetching


tree_Email_Summary put value =
    ModelTree.record [ "uid", "from", "subject", "date", "seen" ] (field_Email_Summary put value)


field_Email_Summary put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Email.Uid.Uid" (ModelTree.Put (\x -> ModelTree.apply put { value | uid = x })) value.uid

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | from = x })) value.from

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | subject = x })) value.subject

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | date = x })) value.date

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | seen = x })) value.seen


tree_Email_Imap_Fetched put value =
    ModelTree.record [ "uid", "seen", "header", "text" ] (field_Email_Imap_Fetched put value)


field_Email_Imap_Fetched put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Email.Uid.Uid" (ModelTree.Put (\x -> ModelTree.apply put { value | uid = x })) value.uid

        1 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | seen = x })) value.seen

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | header = x })) value.header

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text


tree_Email_Types_Field put value =
    case value of
        Email.Types.AddressField ->
            ModelTree.variant "AddressField" 0 ModelTree.noChild names_Email_Types_Field (choose_Email_Types_Field put)

        Email.Types.PasswordField ->
            ModelTree.variant "PasswordField" 0 ModelTree.noChild names_Email_Types_Field (choose_Email_Types_Field put)

        Email.Types.ServerField ->
            ModelTree.variant "ServerField" 0 ModelTree.noChild names_Email_Types_Field (choose_Email_Types_Field put)


names_Email_Types_Field =
    [ "AddressField"
    , "PasswordField"
    , "ServerField"
    ]


choose_Email_Types_Field put i =
    case i of
        0 ->
            ModelTree.apply put Email.Types.AddressField

        1 ->
            ModelTree.apply put Email.Types.PasswordField

        _ ->
            ModelTree.apply put Email.Types.ServerField


tree_Email_Types_UiId put value =
    case value of
        Email.Types.InputField _ ->
            ModelTree.variant "InputField" 1 (args_Email_Types_UiId put value) names_Email_Types_UiId (choose_Email_Types_UiId put)

        Email.Types.LinkButton ->
            ModelTree.variant "LinkButton" 0 (args_Email_Types_UiId put value) names_Email_Types_UiId (choose_Email_Types_UiId put)

        Email.Types.RefreshButton ->
            ModelTree.variant "RefreshButton" 0 (args_Email_Types_UiId put value) names_Email_Types_UiId (choose_Email_Types_UiId put)

        Email.Types.SignOutButton ->
            ModelTree.variant "SignOutButton" 0 (args_Email_Types_UiId put value) names_Email_Types_UiId (choose_Email_Types_UiId put)

        Email.Types.BackButton ->
            ModelTree.variant "BackButton" 0 (args_Email_Types_UiId put value) names_Email_Types_UiId (choose_Email_Types_UiId put)

        Email.Types.MessageButton _ ->
            ModelTree.variant "MessageButton" 1 (args_Email_Types_UiId put value) names_Email_Types_UiId (choose_Email_Types_UiId put)

        Email.Types.OlderMessagesButton ->
            ModelTree.variant "OlderMessagesButton" 0 (args_Email_Types_UiId put value) names_Email_Types_UiId (choose_Email_Types_UiId put)

        Email.Types.NewerButton ->
            ModelTree.variant "NewerButton" 0 (args_Email_Types_UiId put value) names_Email_Types_UiId (choose_Email_Types_UiId put)

        Email.Types.OlderButton ->
            ModelTree.variant "OlderButton" 0 (args_Email_Types_UiId put value) names_Email_Types_UiId (choose_Email_Types_UiId put)

        Email.Types.ListViewport ->
            ModelTree.variant "ListViewport" 0 (args_Email_Types_UiId put value) names_Email_Types_UiId (choose_Email_Types_UiId put)

        Email.Types.MessageViewport _ ->
            ModelTree.variant "MessageViewport" 1 (args_Email_Types_UiId put value) names_Email_Types_UiId (choose_Email_Types_UiId put)

        Email.Types.MessageLink ->
            ModelTree.variant "MessageLink" 0 (args_Email_Types_UiId put value) names_Email_Types_UiId (choose_Email_Types_UiId put)


args_Email_Types_UiId put value i =
    case value of
        Email.Types.InputField a0 ->
            tree_Email_Types_Field (ModelTree.Put (\new -> ModelTree.apply put (Email.Types.InputField new))) a0

        Email.Types.LinkButton ->
            ModelTree.noChild i

        Email.Types.RefreshButton ->
            ModelTree.noChild i

        Email.Types.SignOutButton ->
            ModelTree.noChild i

        Email.Types.BackButton ->
            ModelTree.noChild i

        Email.Types.MessageButton a0 ->
            ModelTree.opaqueTree "Email.Uid.Uid" (ModelTree.Put (\new -> ModelTree.apply put (Email.Types.MessageButton new))) a0

        Email.Types.OlderMessagesButton ->
            ModelTree.noChild i

        Email.Types.NewerButton ->
            ModelTree.noChild i

        Email.Types.OlderButton ->
            ModelTree.noChild i

        Email.Types.ListViewport ->
            ModelTree.noChild i

        Email.Types.MessageViewport a0 ->
            ModelTree.opaqueTree "Email.Uid.Uid" (ModelTree.Put (\new -> ModelTree.apply put (Email.Types.MessageViewport new))) a0

        Email.Types.MessageLink ->
            ModelTree.noChild i


names_Email_Types_UiId =
    [ "LinkButton"
    , "RefreshButton"
    , "SignOutButton"
    , "BackButton"
    , "OlderMessagesButton"
    , "NewerButton"
    , "OlderButton"
    , "ListViewport"
    , "MessageLink"
    ]


choose_Email_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Email.Types.LinkButton

        1 ->
            ModelTree.apply put Email.Types.RefreshButton

        2 ->
            ModelTree.apply put Email.Types.SignOutButton

        3 ->
            ModelTree.apply put Email.Types.BackButton

        4 ->
            ModelTree.apply put Email.Types.OlderMessagesButton

        5 ->
            ModelTree.apply put Email.Types.NewerButton

        6 ->
            ModelTree.apply put Email.Types.OlderButton

        7 ->
            ModelTree.apply put Email.Types.ListViewport

        _ ->
            ModelTree.apply put Email.Types.MessageLink


tree_FilePicker_Model put value =
    ModelTree.maybe (\put1 value1 -> ModelTree.fields [ ( "for", \() -> tree_UiId_App (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | for = x1 })) value1.for ), ( "tab", \() -> tree_FilePicker_Types_Tab (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | tab = x1 })) value1.tab ) ]) put value


tree_FilePicker_Types_Tab put value =
    case value of
        FilePicker.Types.Pictures ->
            ModelTree.variant "Pictures" 0 ModelTree.noChild names_FilePicker_Types_Tab (choose_FilePicker_Types_Tab put)

        FilePicker.Types.Drawings ->
            ModelTree.variant "Drawings" 0 ModelTree.noChild names_FilePicker_Types_Tab (choose_FilePicker_Types_Tab put)

        FilePicker.Types.Songs ->
            ModelTree.variant "Songs" 0 ModelTree.noChild names_FilePicker_Types_Tab (choose_FilePicker_Types_Tab put)

        FilePicker.Types.Videos ->
            ModelTree.variant "Videos" 0 ModelTree.noChild names_FilePicker_Types_Tab (choose_FilePicker_Types_Tab put)

        FilePicker.Types.TextFiles ->
            ModelTree.variant "TextFiles" 0 ModelTree.noChild names_FilePicker_Types_Tab (choose_FilePicker_Types_Tab put)


names_FilePicker_Types_Tab =
    [ "Pictures"
    , "Drawings"
    , "Songs"
    , "Videos"
    , "TextFiles"
    ]


choose_FilePicker_Types_Tab put i =
    case i of
        0 ->
            ModelTree.apply put FilePicker.Types.Pictures

        1 ->
            ModelTree.apply put FilePicker.Types.Drawings

        2 ->
            ModelTree.apply put FilePicker.Types.Songs

        3 ->
            ModelTree.apply put FilePicker.Types.Videos

        _ ->
            ModelTree.apply put FilePicker.Types.TextFiles


tree_FilePicker_Types_UiId put value =
    case value of
        FilePicker.Types.TabButton _ ->
            ModelTree.variant "TabButton" 1 (args_FilePicker_Types_UiId put value) names_FilePicker_Types_UiId (choose_FilePicker_Types_UiId put)

        FilePicker.Types.ChooseButton _ ->
            ModelTree.variant "ChooseButton" 1 (args_FilePicker_Types_UiId put value) names_FilePicker_Types_UiId (choose_FilePicker_Types_UiId put)

        FilePicker.Types.ChooseSvgButton _ ->
            ModelTree.variant "ChooseSvgButton" 1 (args_FilePicker_Types_UiId put value) names_FilePicker_Types_UiId (choose_FilePicker_Types_UiId put)

        FilePicker.Types.CancelButton ->
            ModelTree.variant "CancelButton" 0 (args_FilePicker_Types_UiId put value) names_FilePicker_Types_UiId (choose_FilePicker_Types_UiId put)

        FilePicker.Types.Viewport ->
            ModelTree.variant "Viewport" 0 (args_FilePicker_Types_UiId put value) names_FilePicker_Types_UiId (choose_FilePicker_Types_UiId put)

        FilePicker.Types.Overlay ->
            ModelTree.variant "Overlay" 0 (args_FilePicker_Types_UiId put value) names_FilePicker_Types_UiId (choose_FilePicker_Types_UiId put)


args_FilePicker_Types_UiId put value i =
    case value of
        FilePicker.Types.TabButton a0 ->
            tree_FilePicker_Types_Tab (ModelTree.Put (\new -> ModelTree.apply put (FilePicker.Types.TabButton new))) a0

        FilePicker.Types.ChooseButton a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (FilePicker.Types.ChooseButton new))) a0

        FilePicker.Types.ChooseSvgButton a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (FilePicker.Types.ChooseSvgButton new))) a0

        FilePicker.Types.CancelButton ->
            ModelTree.noChild i

        FilePicker.Types.Viewport ->
            ModelTree.noChild i

        FilePicker.Types.Overlay ->
            ModelTree.noChild i


names_FilePicker_Types_UiId =
    [ "CancelButton"
    , "Viewport"
    , "Overlay"
    ]


choose_FilePicker_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put FilePicker.Types.CancelButton

        1 ->
            ModelTree.apply put FilePicker.Types.Viewport

        _ ->
            ModelTree.apply put FilePicker.Types.Overlay


tree_GameBoy_Catalogue put value =
    case value of
        GameBoy.NotLoaded ->
            ModelTree.variant "NotLoaded" 0 (args_GameBoy_Catalogue put value) names_GameBoy_Catalogue (choose_GameBoy_Catalogue put)

        GameBoy.LoadingPage _ _ ->
            ModelTree.variant "LoadingPage" 2 (args_GameBoy_Catalogue put value) names_GameBoy_Catalogue (choose_GameBoy_Catalogue put)

        GameBoy.Loaded _ ->
            ModelTree.variant "Loaded" 1 (args_GameBoy_Catalogue put value) names_GameBoy_Catalogue (choose_GameBoy_Catalogue put)

        GameBoy.LoadFailed _ ->
            ModelTree.variant "LoadFailed" 1 (args_GameBoy_Catalogue put value) names_GameBoy_Catalogue (choose_GameBoy_Catalogue put)


args_GameBoy_Catalogue put value i =
    case value of
        GameBoy.NotLoaded ->
            ModelTree.noChild i

        GameBoy.LoadingPage a0 a1 ->
            case i of
                0 ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (GameBoy.LoadingPage new a1))) a0

                _ ->
                    ModelTree.list tree_GameBoy_Catalogue_Game (ModelTree.Put (\new -> ModelTree.apply put (GameBoy.LoadingPage a0 new))) a1

        GameBoy.Loaded a0 ->
            ModelTree.list tree_GameBoy_Catalogue_Game (ModelTree.Put (\new -> ModelTree.apply put (GameBoy.Loaded new))) a0

        GameBoy.LoadFailed a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (GameBoy.LoadFailed new))) a0


names_GameBoy_Catalogue =
    [ "NotLoaded"
    ]


choose_GameBoy_Catalogue put _ =
    ModelTree.apply put GameBoy.NotLoaded


tree_GameBoy_Download put value =
    ModelTree.record [ "number", "title", "address" ] (field_GameBoy_Download put value)


field_GameBoy_Download put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address


tree_GameBoy_Game put value =
    ModelTree.record [ "title", "address", "rom", "machine", "saveStates" ] (field_GameBoy_Game put value)


field_GameBoy_Game put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address

        2 ->
            ModelTree.largeData (ModelTree.array ModelTree.int) (ModelTree.Put (\x -> ModelTree.apply put { value | rom = x })) value.rom

        3 ->
            ModelTree.maybe tree_GameBoy_Machine (ModelTree.Put (\x -> ModelTree.apply put { value | machine = x })) value.machine

        _ ->
            ModelTree.seqDict tree_GameBoy_Types_Slot tree_GameBoy_SaveState (ModelTree.Put (\x -> ModelTree.apply put { value | saveStates = x })) value.saveStates


tree_GameBoy_Machine put value =
    tree_Elmboy_GameBoy put value


tree_GameBoy_Model put value =
    ModelTree.record [ "address", "games", "playing", "brightness", "contrast", "catalogue", "slot", "search", "shownCount", "pictures", "download", "requestCount", "notice", "removing" ] (field_GameBoy_Model put value)


field_GameBoy_Model put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address

        1 ->
            ModelTree.list tree_GameBoy_Game (ModelTree.Put (\x -> ModelTree.apply put { value | games = x })) value.games

        2 ->
            ModelTree.maybe tree_GameBoy_Playing (ModelTree.Put (\x -> ModelTree.apply put { value | playing = x })) value.playing

        3 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | brightness = x })) value.brightness

        4 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | contrast = x })) value.contrast

        5 ->
            tree_GameBoy_Catalogue (ModelTree.Put (\x -> ModelTree.apply put { value | catalogue = x })) value.catalogue

        6 ->
            tree_GameBoy_Types_Slot (ModelTree.Put (\x -> ModelTree.apply put { value | slot = x })) value.slot

        7 ->
            tree_GameBoy_Search (ModelTree.Put (\x -> ModelTree.apply put { value | search = x })) value.search

        8 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | shownCount = x })) value.shownCount

        9 ->
            ModelTree.seqDict ModelTree.string tree_GameBoy_PictureEntry (ModelTree.Put (\x -> ModelTree.apply put { value | pictures = x })) value.pictures

        10 ->
            ModelTree.maybe tree_GameBoy_Download (ModelTree.Put (\x -> ModelTree.apply put { value | download = x })) value.download

        11 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | requestCount = x })) value.requestCount

        12 ->
            tree_GameBoy_Notice (ModelTree.Put (\x -> ModelTree.apply put { value | notice = x })) value.notice

        _ ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | removing = x })) value.removing


tree_GameBoy_Notice put value =
    case value of
        GameBoy.NoNotice ->
            ModelTree.variant "NoNotice" 0 (args_GameBoy_Notice put value) names_GameBoy_Notice (choose_GameBoy_Notice put)

        GameBoy.Problem _ ->
            ModelTree.variant "Problem" 1 (args_GameBoy_Notice put value) names_GameBoy_Notice (choose_GameBoy_Notice put)

        GameBoy.Downloaded _ ->
            ModelTree.variant "Downloaded" 1 (args_GameBoy_Notice put value) names_GameBoy_Notice (choose_GameBoy_Notice put)


args_GameBoy_Notice put value i =
    case value of
        GameBoy.NoNotice ->
            ModelTree.noChild i

        GameBoy.Problem a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (GameBoy.Problem new))) a0

        GameBoy.Downloaded a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (GameBoy.Downloaded new))) a0


names_GameBoy_Notice =
    [ "NoNotice"
    ]


choose_GameBoy_Notice put _ =
    ModelTree.apply put GameBoy.NoNotice


tree_GameBoy_Picture put value =
    ModelTree.record [ "drawn", "image" ] (field_GameBoy_Picture put value)


field_GameBoy_Picture put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Elmboy.GameBoyScreen" (ModelTree.Put (\x -> ModelTree.apply put { value | drawn = x })) value.drawn

        _ ->
            tree_Image_Image (ModelTree.Put (\x -> ModelTree.apply put { value | image = x })) value.image


tree_GameBoy_PictureEntry put value =
    ModelTree.record [ "number", "state" ] (field_GameBoy_PictureEntry put value)


field_GameBoy_PictureEntry put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        _ ->
            tree_GameBoy_PictureState (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state


tree_GameBoy_PictureState put value =
    case value of
        GameBoy.PictureLoading ->
            ModelTree.variant "PictureLoading" 0 (args_GameBoy_PictureState put value) names_GameBoy_PictureState (choose_GameBoy_PictureState put)

        GameBoy.PictureLoaded _ ->
            ModelTree.variant "PictureLoaded" 1 (args_GameBoy_PictureState put value) names_GameBoy_PictureState (choose_GameBoy_PictureState put)

        GameBoy.PictureFailed ->
            ModelTree.variant "PictureFailed" 0 (args_GameBoy_PictureState put value) names_GameBoy_PictureState (choose_GameBoy_PictureState put)


args_GameBoy_PictureState put value i =
    case value of
        GameBoy.PictureLoading ->
            ModelTree.noChild i

        GameBoy.PictureLoaded a0 ->
            ModelTree.largeData tree_WebViewer_Picture_Picture (ModelTree.Put (\new -> ModelTree.apply put (GameBoy.PictureLoaded new))) a0

        GameBoy.PictureFailed ->
            ModelTree.noChild i


names_GameBoy_PictureState =
    [ "PictureLoading"
    , "PictureFailed"
    ]


choose_GameBoy_PictureState put i =
    case i of
        0 ->
            ModelTree.apply put GameBoy.PictureLoading

        _ ->
            ModelTree.apply put GameBoy.PictureFailed


tree_GameBoy_Playing put value =
    ModelTree.record [ "game", "machine", "isPaused", "screen", "cyclesLeft", "samples", "sounds", "stateNotice" ] (field_GameBoy_Playing put value)


field_GameBoy_Playing put value i =
    case i of
        0 ->
            tree_GameBoy_Game (ModelTree.Put (\x -> ModelTree.apply put { value | game = x })) value.game

        1 ->
            tree_GameBoy_Machine (ModelTree.Put (\x -> ModelTree.apply put { value | machine = x })) value.machine

        2 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | isPaused = x })) value.isPaused

        3 ->
            ModelTree.maybe tree_GameBoy_Picture (ModelTree.Put (\x -> ModelTree.apply put { value | screen = x })) value.screen

        4 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | cyclesLeft = x })) value.cyclesLeft

        5 ->
            ModelTree.list ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | samples = x })) value.samples

        6 ->
            ModelTree.list tree_GameBoy_SoundChunk (ModelTree.Put (\x -> ModelTree.apply put { value | sounds = x })) value.sounds

        _ ->
            tree_GameBoy_StateNotice (ModelTree.Put (\x -> ModelTree.apply put { value | stateNotice = x })) value.stateNotice


tree_GameBoy_SaveState put value =
    ModelTree.record [ "machine", "screen" ] (field_GameBoy_SaveState put value)


field_GameBoy_SaveState put value i =
    case i of
        0 ->
            tree_GameBoy_Machine (ModelTree.Put (\x -> ModelTree.apply put { value | machine = x })) value.machine

        _ ->
            ModelTree.maybe (ModelTree.opaqueTree "Elmboy.GameBoyScreen") (ModelTree.Put (\x -> ModelTree.apply put { value | screen = x })) value.screen


tree_GameBoy_Search put value =
    ModelTree.record [ "title", "author" ] (field_GameBoy_Search put value)


field_GameBoy_Search put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | author = x })) value.author


tree_GameBoy_SoundChunk put value =
    ModelTree.record [ "startAt", "source" ] (field_GameBoy_SoundChunk put value)


field_GameBoy_SoundChunk put value i =
    case i of
        0 ->
            ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | startAt = x })) value.startAt

        _ ->
            ModelTree.opaqueTree "Audio.Source" (ModelTree.Put (\x -> ModelTree.apply put { value | source = x })) value.source


tree_GameBoy_StateNotice put value =
    case value of
        GameBoy.NoStateNotice ->
            ModelTree.variant "NoStateNotice" 0 (args_GameBoy_StateNotice put value) names_GameBoy_StateNotice (choose_GameBoy_StateNotice put)

        GameBoy.StateSaved _ ->
            ModelTree.variant "StateSaved" 1 (args_GameBoy_StateNotice put value) names_GameBoy_StateNotice (choose_GameBoy_StateNotice put)

        GameBoy.StateLoaded _ ->
            ModelTree.variant "StateLoaded" 1 (args_GameBoy_StateNotice put value) names_GameBoy_StateNotice (choose_GameBoy_StateNotice put)

        GameBoy.SlotEmpty _ ->
            ModelTree.variant "SlotEmpty" 1 (args_GameBoy_StateNotice put value) names_GameBoy_StateNotice (choose_GameBoy_StateNotice put)


args_GameBoy_StateNotice put value i =
    case value of
        GameBoy.NoStateNotice ->
            ModelTree.noChild i

        GameBoy.StateSaved a0 ->
            tree_GameBoy_Types_Slot (ModelTree.Put (\new -> ModelTree.apply put (GameBoy.StateSaved new))) a0

        GameBoy.StateLoaded a0 ->
            tree_GameBoy_Types_Slot (ModelTree.Put (\new -> ModelTree.apply put (GameBoy.StateLoaded new))) a0

        GameBoy.SlotEmpty a0 ->
            tree_GameBoy_Types_Slot (ModelTree.Put (\new -> ModelTree.apply put (GameBoy.SlotEmpty new))) a0


names_GameBoy_StateNotice =
    [ "NoStateNotice"
    ]


choose_GameBoy_StateNotice put _ =
    ModelTree.apply put GameBoy.NoStateNotice


tree_GameBoy_Catalogue_Game put value =
    ModelTree.record [ "title", "authors", "license", "address", "picture" ] (field_GameBoy_Catalogue_Game put value)


field_GameBoy_Catalogue_Game put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        1 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | authors = x })) value.authors

        2 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | license = x })) value.license

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address

        _ ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | picture = x })) value.picture


tree_GameBoy_Types_Slider put value =
    case value of
        GameBoy.Types.Brightness ->
            ModelTree.variant "Brightness" 0 ModelTree.noChild names_GameBoy_Types_Slider (choose_GameBoy_Types_Slider put)

        GameBoy.Types.Contrast ->
            ModelTree.variant "Contrast" 0 ModelTree.noChild names_GameBoy_Types_Slider (choose_GameBoy_Types_Slider put)


names_GameBoy_Types_Slider =
    [ "Brightness"
    , "Contrast"
    ]


choose_GameBoy_Types_Slider put i =
    case i of
        0 ->
            ModelTree.apply put GameBoy.Types.Brightness

        _ ->
            ModelTree.apply put GameBoy.Types.Contrast


tree_GameBoy_Types_Slot put value =
    case value of
        GameBoy.Types.Slot1 ->
            ModelTree.variant "Slot1" 0 ModelTree.noChild names_GameBoy_Types_Slot (choose_GameBoy_Types_Slot put)

        GameBoy.Types.Slot2 ->
            ModelTree.variant "Slot2" 0 ModelTree.noChild names_GameBoy_Types_Slot (choose_GameBoy_Types_Slot put)

        GameBoy.Types.Slot3 ->
            ModelTree.variant "Slot3" 0 ModelTree.noChild names_GameBoy_Types_Slot (choose_GameBoy_Types_Slot put)

        GameBoy.Types.Slot4 ->
            ModelTree.variant "Slot4" 0 ModelTree.noChild names_GameBoy_Types_Slot (choose_GameBoy_Types_Slot put)


names_GameBoy_Types_Slot =
    [ "Slot1"
    , "Slot2"
    , "Slot3"
    , "Slot4"
    ]


choose_GameBoy_Types_Slot put i =
    case i of
        0 ->
            ModelTree.apply put GameBoy.Types.Slot1

        1 ->
            ModelTree.apply put GameBoy.Types.Slot2

        2 ->
            ModelTree.apply put GameBoy.Types.Slot3

        _ ->
            ModelTree.apply put GameBoy.Types.Slot4


tree_GameBoy_Types_UiId put value =
    case value of
        GameBoy.Types.AddressInput ->
            ModelTree.variant "AddressInput" 0 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.DownloadAddressButton ->
            ModelTree.variant "DownloadAddressButton" 0 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.PlayButton _ ->
            ModelTree.variant "PlayButton" 1 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.RemoveButton _ ->
            ModelTree.variant "RemoveButton" 1 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.DownloadButton _ ->
            ModelTree.variant "DownloadButton" 1 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.ReloadListButton ->
            ModelTree.variant "ReloadListButton" 0 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.TitleInput ->
            ModelTree.variant "TitleInput" 0 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.AuthorInput ->
            ModelTree.variant "AuthorInput" 0 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.ClearSearchButton ->
            ModelTree.variant "ClearSearchButton" 0 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.MoreButton ->
            ModelTree.variant "MoreButton" 0 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.AuthorLink ->
            ModelTree.variant "AuthorLink" 0 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.GamesViewport ->
            ModelTree.variant "GamesViewport" 0 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.GamesButton ->
            ModelTree.variant "GamesButton" 0 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.PauseButton ->
            ModelTree.variant "PauseButton" 0 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.StartOverButton ->
            ModelTree.variant "StartOverButton" 0 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.SlotButton _ ->
            ModelTree.variant "SlotButton" 1 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.SaveStateButton ->
            ModelTree.variant "SaveStateButton" 0 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.LoadStateButton ->
            ModelTree.variant "LoadStateButton" 0 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.Slider _ ->
            ModelTree.variant "Slider" 1 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)

        GameBoy.Types.Link ->
            ModelTree.variant "Link" 0 (args_GameBoy_Types_UiId put value) names_GameBoy_Types_UiId (choose_GameBoy_Types_UiId put)


args_GameBoy_Types_UiId put value i =
    case value of
        GameBoy.Types.AddressInput ->
            ModelTree.noChild i

        GameBoy.Types.DownloadAddressButton ->
            ModelTree.noChild i

        GameBoy.Types.PlayButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (GameBoy.Types.PlayButton new))) a0

        GameBoy.Types.RemoveButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (GameBoy.Types.RemoveButton new))) a0

        GameBoy.Types.DownloadButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (GameBoy.Types.DownloadButton new))) a0

        GameBoy.Types.ReloadListButton ->
            ModelTree.noChild i

        GameBoy.Types.TitleInput ->
            ModelTree.noChild i

        GameBoy.Types.AuthorInput ->
            ModelTree.noChild i

        GameBoy.Types.ClearSearchButton ->
            ModelTree.noChild i

        GameBoy.Types.MoreButton ->
            ModelTree.noChild i

        GameBoy.Types.AuthorLink ->
            ModelTree.noChild i

        GameBoy.Types.GamesViewport ->
            ModelTree.noChild i

        GameBoy.Types.GamesButton ->
            ModelTree.noChild i

        GameBoy.Types.PauseButton ->
            ModelTree.noChild i

        GameBoy.Types.StartOverButton ->
            ModelTree.noChild i

        GameBoy.Types.SlotButton a0 ->
            tree_GameBoy_Types_Slot (ModelTree.Put (\new -> ModelTree.apply put (GameBoy.Types.SlotButton new))) a0

        GameBoy.Types.SaveStateButton ->
            ModelTree.noChild i

        GameBoy.Types.LoadStateButton ->
            ModelTree.noChild i

        GameBoy.Types.Slider a0 ->
            tree_GameBoy_Types_Slider (ModelTree.Put (\new -> ModelTree.apply put (GameBoy.Types.Slider new))) a0

        GameBoy.Types.Link ->
            ModelTree.noChild i


names_GameBoy_Types_UiId =
    [ "AddressInput"
    , "DownloadAddressButton"
    , "ReloadListButton"
    , "TitleInput"
    , "AuthorInput"
    , "ClearSearchButton"
    , "MoreButton"
    , "AuthorLink"
    , "GamesViewport"
    , "GamesButton"
    , "PauseButton"
    , "StartOverButton"
    , "SaveStateButton"
    , "LoadStateButton"
    , "Link"
    ]


choose_GameBoy_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put GameBoy.Types.AddressInput

        1 ->
            ModelTree.apply put GameBoy.Types.DownloadAddressButton

        2 ->
            ModelTree.apply put GameBoy.Types.ReloadListButton

        3 ->
            ModelTree.apply put GameBoy.Types.TitleInput

        4 ->
            ModelTree.apply put GameBoy.Types.AuthorInput

        5 ->
            ModelTree.apply put GameBoy.Types.ClearSearchButton

        6 ->
            ModelTree.apply put GameBoy.Types.MoreButton

        7 ->
            ModelTree.apply put GameBoy.Types.AuthorLink

        8 ->
            ModelTree.apply put GameBoy.Types.GamesViewport

        9 ->
            ModelTree.apply put GameBoy.Types.GamesButton

        10 ->
            ModelTree.apply put GameBoy.Types.PauseButton

        11 ->
            ModelTree.apply put GameBoy.Types.StartOverButton

        12 ->
            ModelTree.apply put GameBoy.Types.SaveStateButton

        13 ->
            ModelTree.apply put GameBoy.Types.LoadStateButton

        _ ->
            ModelTree.apply put GameBoy.Types.Link


tree_Git_Types_Checkout put value =
    ModelTree.record [ "sha", "generation", "todo", "waiting", "files", "error", "forStash" ] (field_Git_Types_Checkout put value)


field_Git_Types_Checkout put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Git.CommitHash.CommitHash" (ModelTree.Put (\x -> ModelTree.apply put { value | sha = x })) value.sha

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | generation = x })) value.generation

        2 ->
            ModelTree.list (ModelTree.tuple2 ModelTree.int ModelTree.string) (ModelTree.Put (\x -> ModelTree.apply put { value | todo = x })) value.todo

        3 ->
            ModelTree.list (ModelTree.tuple2 ModelTree.int ModelTree.string) (ModelTree.Put (\x -> ModelTree.apply put { value | waiting = x })) value.waiting

        4 ->
            ModelTree.seqDict ModelTree.string ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | files = x })) value.files

        5 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | error = x })) value.error

        _ ->
            ModelTree.maybe (ModelTree.opaqueTree "Code.StashId.StashId") (ModelTree.Put (\x -> ModelTree.apply put { value | forStash = x })) value.forStash


tree_Git_Types_Commit put value =
    ModelTree.record [ "sha", "parents", "subject", "description", "author", "time" ] (field_Git_Types_Commit put value)


field_Git_Types_Commit put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Git.CommitHash.CommitHash" (ModelTree.Put (\x -> ModelTree.apply put { value | sha = x })) value.sha

        1 ->
            ModelTree.list (ModelTree.opaqueTree "Git.CommitHash.CommitHash") (ModelTree.Put (\x -> ModelTree.apply put { value | parents = x })) value.parents

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | subject = x })) value.subject

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | description = x })) value.description

        4 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | author = x })) value.author

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | time = x })) value.time


tree_Git_Types_Detail put value =
    case value of
        Git.Types.DetailLoading ->
            ModelTree.variant "DetailLoading" 0 (args_Git_Types_Detail put value) names_Git_Types_Detail (choose_Git_Types_Detail put)

        Git.Types.DetailFailed _ ->
            ModelTree.variant "DetailFailed" 1 (args_Git_Types_Detail put value) names_Git_Types_Detail (choose_Git_Types_Detail put)

        Git.Types.DetailFiles _ ->
            ModelTree.variant "DetailFiles" 1 (args_Git_Types_Detail put value) names_Git_Types_Detail (choose_Git_Types_Detail put)


args_Git_Types_Detail put value i =
    case value of
        Git.Types.DetailLoading ->
            ModelTree.noChild i

        Git.Types.DetailFailed a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Git.Types.DetailFailed new))) a0

        Git.Types.DetailFiles a0 ->
            ModelTree.list tree_Git_Types_FileChange (ModelTree.Put (\new -> ModelTree.apply put (Git.Types.DetailFiles new))) a0


names_Git_Types_Detail =
    [ "DetailLoading"
    ]


choose_Git_Types_Detail put _ =
    ModelTree.apply put Git.Types.DetailLoading


tree_Git_Types_FileChange put value =
    ModelTree.record [ "filename", "status", "patch" ] (field_Git_Types_FileChange put value)


field_Git_Types_FileChange put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | filename = x })) value.filename

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | status = x })) value.status

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | patch = x })) value.patch


tree_Git_Types_Head put value =
    ModelTree.record [ "name", "sha" ] (field_Git_Types_Head put value)


field_Git_Types_Head put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        _ ->
            ModelTree.opaqueTree "Git.CommitHash.CommitHash" (ModelTree.Put (\x -> ModelTree.apply put { value | sha = x })) value.sha


tree_Git_Types_Model put value =
    ModelTree.record [ "generation", "waiting", "heads", "commits", "error", "selected", "details", "baseCommit", "bases", "baseGeneration", "baseWaiting", "asked", "checkout" ] (field_Git_Types_Model put value)


field_Git_Types_Model put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | generation = x })) value.generation

        1 ->
            ModelTree.list (ModelTree.tuple2 ModelTree.int ModelTree.string) (ModelTree.Put (\x -> ModelTree.apply put { value | waiting = x })) value.waiting

        2 ->
            ModelTree.list tree_Git_Types_Head (ModelTree.Put (\x -> ModelTree.apply put { value | heads = x })) value.heads

        3 ->
            ModelTree.seqDict (ModelTree.opaqueTree "Git.CommitHash.CommitHash") tree_Git_Types_Commit (ModelTree.Put (\x -> ModelTree.apply put { value | commits = x })) value.commits

        4 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | error = x })) value.error

        5 ->
            ModelTree.maybe (ModelTree.opaqueTree "Git.CommitHash.CommitHash") (ModelTree.Put (\x -> ModelTree.apply put { value | selected = x })) value.selected

        6 ->
            ModelTree.seqDict (ModelTree.opaqueTree "Git.CommitHash.CommitHash") tree_Git_Types_Detail (ModelTree.Put (\x -> ModelTree.apply put { value | details = x })) value.details

        7 ->
            ModelTree.opaqueTree "Git.CommitHash.CommitHash" (ModelTree.Put (\x -> ModelTree.apply put { value | baseCommit = x })) value.baseCommit

        8 ->
            ModelTree.seqDict ModelTree.string (ModelTree.maybe ModelTree.string) (ModelTree.Put (\x -> ModelTree.apply put { value | bases = x })) value.bases

        9 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | baseGeneration = x })) value.baseGeneration

        10 ->
            ModelTree.list (ModelTree.tuple2 ModelTree.int ModelTree.string) (ModelTree.Put (\x -> ModelTree.apply put { value | baseWaiting = x })) value.baseWaiting

        11 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | asked = x })) value.asked

        _ ->
            ModelTree.maybe tree_Git_Types_Checkout (ModelTree.Put (\x -> ModelTree.apply put { value | checkout = x })) value.checkout


tree_Git_Types_UiId put value =
    case value of
        Git.Types.RefreshButton ->
            ModelTree.variant "RefreshButton" 0 (args_Git_Types_UiId put value) names_Git_Types_UiId (choose_Git_Types_UiId put)

        Git.Types.PullButton ->
            ModelTree.variant "PullButton" 0 (args_Git_Types_UiId put value) names_Git_Types_UiId (choose_Git_Types_UiId put)

        Git.Types.ListViewport ->
            ModelTree.variant "ListViewport" 0 (args_Git_Types_UiId put value) names_Git_Types_UiId (choose_Git_Types_UiId put)

        Git.Types.RowButton _ ->
            ModelTree.variant "RowButton" 1 (args_Git_Types_UiId put value) names_Git_Types_UiId (choose_Git_Types_UiId put)

        Git.Types.CheckoutButton _ ->
            ModelTree.variant "CheckoutButton" 1 (args_Git_Types_UiId put value) names_Git_Types_UiId (choose_Git_Types_UiId put)

        Git.Types.ApplyStashButton _ ->
            ModelTree.variant "ApplyStashButton" 1 (args_Git_Types_UiId put value) names_Git_Types_UiId (choose_Git_Types_UiId put)

        Git.Types.DropStashButton _ ->
            ModelTree.variant "DropStashButton" 1 (args_Git_Types_UiId put value) names_Git_Types_UiId (choose_Git_Types_UiId put)

        Git.Types.DetailViewport ->
            ModelTree.variant "DetailViewport" 0 (args_Git_Types_UiId put value) names_Git_Types_UiId (choose_Git_Types_UiId put)

        Git.Types.OlderButton ->
            ModelTree.variant "OlderButton" 0 (args_Git_Types_UiId put value) names_Git_Types_UiId (choose_Git_Types_UiId put)


args_Git_Types_UiId put value i =
    case value of
        Git.Types.RefreshButton ->
            ModelTree.noChild i

        Git.Types.PullButton ->
            ModelTree.noChild i

        Git.Types.ListViewport ->
            ModelTree.noChild i

        Git.Types.RowButton a0 ->
            ModelTree.opaqueTree "Git.CommitHash.CommitHash" (ModelTree.Put (\new -> ModelTree.apply put (Git.Types.RowButton new))) a0

        Git.Types.CheckoutButton a0 ->
            ModelTree.opaqueTree "Git.CommitHash.CommitHash" (ModelTree.Put (\new -> ModelTree.apply put (Git.Types.CheckoutButton new))) a0

        Git.Types.ApplyStashButton a0 ->
            ModelTree.opaqueTree "Code.StashId.StashId" (ModelTree.Put (\new -> ModelTree.apply put (Git.Types.ApplyStashButton new))) a0

        Git.Types.DropStashButton a0 ->
            ModelTree.opaqueTree "Code.StashId.StashId" (ModelTree.Put (\new -> ModelTree.apply put (Git.Types.DropStashButton new))) a0

        Git.Types.DetailViewport ->
            ModelTree.noChild i

        Git.Types.OlderButton ->
            ModelTree.noChild i


names_Git_Types_UiId =
    [ "RefreshButton"
    , "PullButton"
    , "ListViewport"
    , "DetailViewport"
    , "OlderButton"
    ]


choose_Git_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Git.Types.RefreshButton

        1 ->
            ModelTree.apply put Git.Types.PullButton

        2 ->
            ModelTree.apply put Git.Types.ListViewport

        3 ->
            ModelTree.apply put Git.Types.DetailViewport

        _ ->
            ModelTree.apply put Git.Types.OlderButton


tree_GoGame_Game put value =
    ModelTree.record [ "level", "side", "handicap", "rules", "seed", "moves", "position", "thinking", "looking", "looks", "hint", "refused", "phase", "confirmResign", "browsing", "sounds" ] (field_GoGame_Game put value)


field_GoGame_Game put value i =
    case i of
        0 ->
            tree_GoGame_Bot_Level (ModelTree.Put (\x -> ModelTree.apply put { value | level = x })) value.level

        1 ->
            tree_GoGame_Rules_Side (ModelTree.Put (\x -> ModelTree.apply put { value | side = x })) value.side

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | handicap = x })) value.handicap

        3 ->
            tree_GoGame_Rules_Ruleset (ModelTree.Put (\x -> ModelTree.apply put { value | rules = x })) value.rules

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | seed = x })) value.seed

        5 ->
            ModelTree.list tree_GoGame_Rules_Move (ModelTree.Put (\x -> ModelTree.apply put { value | moves = x })) value.moves

        6 ->
            tree_GoGame_Rules_Position (ModelTree.Put (\x -> ModelTree.apply put { value | position = x })) value.position

        7 ->
            ModelTree.maybe tree_GoGame_Thinking (ModelTree.Put (\x -> ModelTree.apply put { value | thinking = x })) value.thinking

        8 ->
            ModelTree.maybe tree_GoGame_Looking (ModelTree.Put (\x -> ModelTree.apply put { value | looking = x })) value.looking

        9 ->
            ModelTree.seqDict (ModelTree.opaqueTree "GoGame.MoveCount") tree_GoGame_Bot_Analysis (ModelTree.Put (\x -> ModelTree.apply put { value | looks = x })) value.looks

        10 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | hint = x })) value.hint

        11 ->
            ModelTree.maybe tree_GoGame_Rules_Refusal (ModelTree.Put (\x -> ModelTree.apply put { value | refused = x })) value.refused

        12 ->
            ModelTree.opaqueTree "GoGame.Phase" (ModelTree.Put (\x -> ModelTree.apply put { value | phase = x })) value.phase

        13 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | confirmResign = x })) value.confirmResign

        14 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | browsing = x })) value.browsing

        _ ->
            tree_Chess_Sounds_Model (ModelTree.Put (\x -> ModelTree.apply put { value | sounds = x })) value.sounds


tree_GoGame_Looking put value =
    ModelTree.record [ "id", "at" ] (field_GoGame_Looking put value)


field_GoGame_Looking put value i =
    case i of
        0 ->
            tree_GoGame_Types_JobId (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        _ ->
            ModelTree.opaqueTree "GoGame.MoveCount" (ModelTree.Put (\x -> ModelTree.apply put { value | at = x })) value.at


tree_GoGame_Model put value =
    ModelTree.record [ "level", "side", "handicap", "rules", "game", "showEstimate", "jobCount" ] (field_GoGame_Model put value)


field_GoGame_Model put value i =
    case i of
        0 ->
            tree_GoGame_Bot_Level (ModelTree.Put (\x -> ModelTree.apply put { value | level = x })) value.level

        1 ->
            ModelTree.maybe tree_GoGame_Rules_Side (ModelTree.Put (\x -> ModelTree.apply put { value | side = x })) value.side

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | handicap = x })) value.handicap

        3 ->
            tree_GoGame_Rules_Ruleset (ModelTree.Put (\x -> ModelTree.apply put { value | rules = x })) value.rules

        4 ->
            ModelTree.maybe tree_GoGame_Game (ModelTree.Put (\x -> ModelTree.apply put { value | game = x })) value.game

        5 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | showEstimate = x })) value.showEstimate

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | jobCount = x })) value.jobCount


tree_GoGame_Thinking put value =
    ModelTree.record [ "id", "purpose" ] (field_GoGame_Thinking put value)


field_GoGame_Thinking put value i =
    case i of
        0 ->
            tree_GoGame_Types_JobId (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        _ ->
            ModelTree.opaqueTree "GoGame.Purpose" (ModelTree.Put (\x -> ModelTree.apply put { value | purpose = x })) value.purpose


tree_GoGame_Bot_Analysis put value =
    ModelTree.record [ "moves", "blackWins", "blackLead", "ownership" ] (field_GoGame_Bot_Analysis put value)


field_GoGame_Bot_Analysis put value i =
    case i of
        0 ->
            ModelTree.list (ModelTree.tuple2 tree_GoGame_Rules_Move ModelTree.float) (ModelTree.Put (\x -> ModelTree.apply put { value | moves = x })) value.moves

        1 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | blackWins = x })) value.blackWins

        2 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | blackLead = x })) value.blackLead

        _ ->
            ModelTree.list ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | ownership = x })) value.ownership


tree_GoGame_Bot_Job put value =
    ModelTree.record [ "rules", "handicap", "moves", "komi" ] (field_GoGame_Bot_Job put value)


field_GoGame_Bot_Job put value i =
    case i of
        0 ->
            tree_GoGame_Rules_Ruleset (ModelTree.Put (\x -> ModelTree.apply put { value | rules = x })) value.rules

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | handicap = x })) value.handicap

        2 ->
            ModelTree.list tree_GoGame_Rules_Move (ModelTree.Put (\x -> ModelTree.apply put { value | moves = x })) value.moves

        _ ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | komi = x })) value.komi


tree_GoGame_Bot_Level put value =
    case value of
        GoGame.Bot.Beginner ->
            ModelTree.variant "Beginner" 0 ModelTree.noChild names_GoGame_Bot_Level (choose_GoGame_Bot_Level put)

        GoGame.Bot.Easy ->
            ModelTree.variant "Easy" 0 ModelTree.noChild names_GoGame_Bot_Level (choose_GoGame_Bot_Level put)

        GoGame.Bot.Medium ->
            ModelTree.variant "Medium" 0 ModelTree.noChild names_GoGame_Bot_Level (choose_GoGame_Bot_Level put)

        GoGame.Bot.Hard ->
            ModelTree.variant "Hard" 0 ModelTree.noChild names_GoGame_Bot_Level (choose_GoGame_Bot_Level put)


names_GoGame_Bot_Level =
    [ "Beginner"
    , "Easy"
    , "Medium"
    , "Hard"
    ]


choose_GoGame_Bot_Level put i =
    case i of
        0 ->
            ModelTree.apply put GoGame.Bot.Beginner

        1 ->
            ModelTree.apply put GoGame.Bot.Easy

        2 ->
            ModelTree.apply put GoGame.Bot.Medium

        _ ->
            ModelTree.apply put GoGame.Bot.Hard


tree_GoGame_Rules_Move put value =
    case value of
        GoGame.Rules.Play _ ->
            ModelTree.variant "Play" 1 (args_GoGame_Rules_Move put value) names_GoGame_Rules_Move (choose_GoGame_Rules_Move put)

        GoGame.Rules.Pass ->
            ModelTree.variant "Pass" 0 (args_GoGame_Rules_Move put value) names_GoGame_Rules_Move (choose_GoGame_Rules_Move put)


args_GoGame_Rules_Move put value i =
    case value of
        GoGame.Rules.Play a0 ->
            tree_GoGame_Rules_Point (ModelTree.Put (\new -> ModelTree.apply put (GoGame.Rules.Play new))) a0

        GoGame.Rules.Pass ->
            ModelTree.noChild i


names_GoGame_Rules_Move =
    [ "Pass"
    ]


choose_GoGame_Rules_Move put _ =
    ModelTree.apply put GoGame.Rules.Pass


tree_GoGame_Rules_Point put value =
    case value of
        GoGame.Rules.Point _ ->
            ModelTree.variant "Point" 1 (args_GoGame_Rules_Point put value) [] (ModelTree.unchanged put value)


args_GoGame_Rules_Point put value i =
    case value of
        GoGame.Rules.Point a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (GoGame.Rules.Point new))) a0


tree_GoGame_Rules_Position put value =
    ModelTree.record [ "stones", "turn", "ko", "blackTook", "whiteTook", "passes" ] (field_GoGame_Rules_Position put value)


field_GoGame_Rules_Position put value i =
    case i of
        0 ->
            ModelTree.array (ModelTree.maybe tree_GoGame_Rules_Side) (ModelTree.Put (\x -> ModelTree.apply put { value | stones = x })) value.stones

        1 ->
            tree_GoGame_Rules_Side (ModelTree.Put (\x -> ModelTree.apply put { value | turn = x })) value.turn

        2 ->
            ModelTree.maybe tree_GoGame_Rules_Point (ModelTree.Put (\x -> ModelTree.apply put { value | ko = x })) value.ko

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | blackTook = x })) value.blackTook

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | whiteTook = x })) value.whiteTook

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | passes = x })) value.passes


tree_GoGame_Rules_Refusal put value =
    case value of
        GoGame.Rules.Occupied ->
            ModelTree.variant "Occupied" 0 ModelTree.noChild names_GoGame_Rules_Refusal (choose_GoGame_Rules_Refusal put)

        GoGame.Rules.Suicide ->
            ModelTree.variant "Suicide" 0 ModelTree.noChild names_GoGame_Rules_Refusal (choose_GoGame_Rules_Refusal put)

        GoGame.Rules.Ko ->
            ModelTree.variant "Ko" 0 ModelTree.noChild names_GoGame_Rules_Refusal (choose_GoGame_Rules_Refusal put)


names_GoGame_Rules_Refusal =
    [ "Occupied"
    , "Suicide"
    , "Ko"
    ]


choose_GoGame_Rules_Refusal put i =
    case i of
        0 ->
            ModelTree.apply put GoGame.Rules.Occupied

        1 ->
            ModelTree.apply put GoGame.Rules.Suicide

        _ ->
            ModelTree.apply put GoGame.Rules.Ko


tree_GoGame_Rules_Ruleset put value =
    case value of
        GoGame.Rules.Chinese ->
            ModelTree.variant "Chinese" 0 ModelTree.noChild names_GoGame_Rules_Ruleset (choose_GoGame_Rules_Ruleset put)

        GoGame.Rules.Japanese ->
            ModelTree.variant "Japanese" 0 ModelTree.noChild names_GoGame_Rules_Ruleset (choose_GoGame_Rules_Ruleset put)


names_GoGame_Rules_Ruleset =
    [ "Chinese"
    , "Japanese"
    ]


choose_GoGame_Rules_Ruleset put i =
    case i of
        0 ->
            ModelTree.apply put GoGame.Rules.Chinese

        _ ->
            ModelTree.apply put GoGame.Rules.Japanese


tree_GoGame_Rules_Side put value =
    case value of
        GoGame.Rules.Black ->
            ModelTree.variant "Black" 0 ModelTree.noChild names_GoGame_Rules_Side (choose_GoGame_Rules_Side put)

        GoGame.Rules.White ->
            ModelTree.variant "White" 0 ModelTree.noChild names_GoGame_Rules_Side (choose_GoGame_Rules_Side put)


names_GoGame_Rules_Side =
    [ "Black"
    , "White"
    ]


choose_GoGame_Rules_Side put i =
    case i of
        0 ->
            ModelTree.apply put GoGame.Rules.Black

        _ ->
            ModelTree.apply put GoGame.Rules.White


tree_GoGame_Types_JobId put value =
    case value of
        GoGame.Types.JobId _ ->
            ModelTree.variant "JobId" 1 (args_GoGame_Types_JobId put value) [] (ModelTree.unchanged put value)


args_GoGame_Types_JobId put value i =
    case value of
        GoGame.Types.JobId a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (GoGame.Types.JobId new))) a0


tree_GoGame_Types_UiId put value =
    case value of
        GoGame.Types.Intersection _ ->
            ModelTree.variant "Intersection" 1 (args_GoGame_Types_UiId put value) names_GoGame_Types_UiId (choose_GoGame_Types_UiId put)

        GoGame.Types.ChooseLevel _ ->
            ModelTree.variant "ChooseLevel" 1 (args_GoGame_Types_UiId put value) names_GoGame_Types_UiId (choose_GoGame_Types_UiId put)

        GoGame.Types.ChooseSide _ ->
            ModelTree.variant "ChooseSide" 1 (args_GoGame_Types_UiId put value) names_GoGame_Types_UiId (choose_GoGame_Types_UiId put)

        GoGame.Types.ChooseRules _ ->
            ModelTree.variant "ChooseRules" 1 (args_GoGame_Types_UiId put value) names_GoGame_Types_UiId (choose_GoGame_Types_UiId put)

        GoGame.Types.ChooseHandicap _ ->
            ModelTree.variant "ChooseHandicap" 1 (args_GoGame_Types_UiId put value) names_GoGame_Types_UiId (choose_GoGame_Types_UiId put)

        GoGame.Types.StartGame ->
            ModelTree.variant "StartGame" 0 (args_GoGame_Types_UiId put value) names_GoGame_Types_UiId (choose_GoGame_Types_UiId put)

        GoGame.Types.PassTurn ->
            ModelTree.variant "PassTurn" 0 (args_GoGame_Types_UiId put value) names_GoGame_Types_UiId (choose_GoGame_Types_UiId put)

        GoGame.Types.TakeBack ->
            ModelTree.variant "TakeBack" 0 (args_GoGame_Types_UiId put value) names_GoGame_Types_UiId (choose_GoGame_Types_UiId put)

        GoGame.Types.Hint ->
            ModelTree.variant "Hint" 0 (args_GoGame_Types_UiId put value) names_GoGame_Types_UiId (choose_GoGame_Types_UiId put)

        GoGame.Types.Estimate ->
            ModelTree.variant "Estimate" 0 (args_GoGame_Types_UiId put value) names_GoGame_Types_UiId (choose_GoGame_Types_UiId put)

        GoGame.Types.Resign ->
            ModelTree.variant "Resign" 0 (args_GoGame_Types_UiId put value) names_GoGame_Types_UiId (choose_GoGame_Types_UiId put)

        GoGame.Types.CancelResign ->
            ModelTree.variant "CancelResign" 0 (args_GoGame_Types_UiId put value) names_GoGame_Types_UiId (choose_GoGame_Types_UiId put)

        GoGame.Types.PlayOn ->
            ModelTree.variant "PlayOn" 0 (args_GoGame_Types_UiId put value) names_GoGame_Types_UiId (choose_GoGame_Types_UiId put)

        GoGame.Types.NewGame ->
            ModelTree.variant "NewGame" 0 (args_GoGame_Types_UiId put value) names_GoGame_Types_UiId (choose_GoGame_Types_UiId put)

        GoGame.Types.Earlier ->
            ModelTree.variant "Earlier" 0 (args_GoGame_Types_UiId put value) names_GoGame_Types_UiId (choose_GoGame_Types_UiId put)

        GoGame.Types.Later ->
            ModelTree.variant "Later" 0 (args_GoGame_Types_UiId put value) names_GoGame_Types_UiId (choose_GoGame_Types_UiId put)

        GoGame.Types.Present ->
            ModelTree.variant "Present" 0 (args_GoGame_Types_UiId put value) names_GoGame_Types_UiId (choose_GoGame_Types_UiId put)


args_GoGame_Types_UiId put value i =
    case value of
        GoGame.Types.Intersection a0 ->
            tree_GoGame_Rules_Point (ModelTree.Put (\new -> ModelTree.apply put (GoGame.Types.Intersection new))) a0

        GoGame.Types.ChooseLevel a0 ->
            tree_GoGame_Bot_Level (ModelTree.Put (\new -> ModelTree.apply put (GoGame.Types.ChooseLevel new))) a0

        GoGame.Types.ChooseSide a0 ->
            ModelTree.maybe tree_GoGame_Rules_Side (ModelTree.Put (\new -> ModelTree.apply put (GoGame.Types.ChooseSide new))) a0

        GoGame.Types.ChooseRules a0 ->
            tree_GoGame_Rules_Ruleset (ModelTree.Put (\new -> ModelTree.apply put (GoGame.Types.ChooseRules new))) a0

        GoGame.Types.ChooseHandicap a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (GoGame.Types.ChooseHandicap new))) a0

        GoGame.Types.StartGame ->
            ModelTree.noChild i

        GoGame.Types.PassTurn ->
            ModelTree.noChild i

        GoGame.Types.TakeBack ->
            ModelTree.noChild i

        GoGame.Types.Hint ->
            ModelTree.noChild i

        GoGame.Types.Estimate ->
            ModelTree.noChild i

        GoGame.Types.Resign ->
            ModelTree.noChild i

        GoGame.Types.CancelResign ->
            ModelTree.noChild i

        GoGame.Types.PlayOn ->
            ModelTree.noChild i

        GoGame.Types.NewGame ->
            ModelTree.noChild i

        GoGame.Types.Earlier ->
            ModelTree.noChild i

        GoGame.Types.Later ->
            ModelTree.noChild i

        GoGame.Types.Present ->
            ModelTree.noChild i


names_GoGame_Types_UiId =
    [ "StartGame"
    , "PassTurn"
    , "TakeBack"
    , "Hint"
    , "Estimate"
    , "Resign"
    , "CancelResign"
    , "PlayOn"
    , "NewGame"
    , "Earlier"
    , "Later"
    , "Present"
    ]


choose_GoGame_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put GoGame.Types.StartGame

        1 ->
            ModelTree.apply put GoGame.Types.PassTurn

        2 ->
            ModelTree.apply put GoGame.Types.TakeBack

        3 ->
            ModelTree.apply put GoGame.Types.Hint

        4 ->
            ModelTree.apply put GoGame.Types.Estimate

        5 ->
            ModelTree.apply put GoGame.Types.Resign

        6 ->
            ModelTree.apply put GoGame.Types.CancelResign

        7 ->
            ModelTree.apply put GoGame.Types.PlayOn

        8 ->
            ModelTree.apply put GoGame.Types.NewGame

        9 ->
            ModelTree.apply put GoGame.Types.Earlier

        10 ->
            ModelTree.apply put GoGame.Types.Later

        _ ->
            ModelTree.apply put GoGame.Types.Present


tree_HackerNews_CommentsState put value =
    case value of
        HackerNews.CommentsLoading ->
            ModelTree.variant "CommentsLoading" 0 (args_HackerNews_CommentsState put value) names_HackerNews_CommentsState (choose_HackerNews_CommentsState put)

        HackerNews.CommentsLoaded _ ->
            ModelTree.variant "CommentsLoaded" 1 (args_HackerNews_CommentsState put value) names_HackerNews_CommentsState (choose_HackerNews_CommentsState put)

        HackerNews.CommentsLoadFailed _ ->
            ModelTree.variant "CommentsLoadFailed" 1 (args_HackerNews_CommentsState put value) names_HackerNews_CommentsState (choose_HackerNews_CommentsState put)


args_HackerNews_CommentsState put value i =
    case value of
        HackerNews.CommentsLoading ->
            ModelTree.noChild i

        HackerNews.CommentsLoaded a0 ->
            tree_HackerNews_PostPage (ModelTree.Put (\new -> ModelTree.apply put (HackerNews.CommentsLoaded new))) a0

        HackerNews.CommentsLoadFailed a0 ->
            tree_Effect_HttpError (ModelTree.Put (\new -> ModelTree.apply put (HackerNews.CommentsLoadFailed new))) a0


names_HackerNews_CommentsState =
    [ "CommentsLoading"
    ]


choose_HackerNews_CommentsState put _ =
    ModelTree.apply put HackerNews.CommentsLoading


tree_HackerNews_HackerNewsState put value =
    case value of
        HackerNews.NotLoading ->
            ModelTree.variant "NotLoading" 0 (args_HackerNews_HackerNewsState put value) names_HackerNews_HackerNewsState (choose_HackerNews_HackerNewsState put)

        HackerNews.Loading _ ->
            ModelTree.variant "Loading" 1 (args_HackerNews_HackerNewsState put value) names_HackerNews_HackerNewsState (choose_HackerNews_HackerNewsState put)

        HackerNews.Loaded _ ->
            ModelTree.variant "Loaded" 1 (args_HackerNews_HackerNewsState put value) names_HackerNews_HackerNewsState (choose_HackerNews_HackerNewsState put)

        HackerNews.LoadFailed _ _ ->
            ModelTree.variant "LoadFailed" 2 (args_HackerNews_HackerNewsState put value) names_HackerNews_HackerNewsState (choose_HackerNews_HackerNewsState put)


args_HackerNews_HackerNewsState put value i =
    case value of
        HackerNews.NotLoading ->
            ModelTree.noChild i

        HackerNews.Loading a0 ->
            ModelTree.maybe (ModelTree.list tree_HackerNews_Types_Post) (ModelTree.Put (\new -> ModelTree.apply put (HackerNews.Loading new))) a0

        HackerNews.Loaded a0 ->
            ModelTree.list tree_HackerNews_Types_Post (ModelTree.Put (\new -> ModelTree.apply put (HackerNews.Loaded new))) a0

        HackerNews.LoadFailed a0 a1 ->
            case i of
                0 ->
                    tree_Effect_HttpError (ModelTree.Put (\new -> ModelTree.apply put (HackerNews.LoadFailed new a1))) a0

                _ ->
                    ModelTree.list tree_HackerNews_Types_Post (ModelTree.Put (\new -> ModelTree.apply put (HackerNews.LoadFailed a0 new))) a1


names_HackerNews_HackerNewsState =
    [ "NotLoading"
    ]


choose_HackerNews_HackerNewsState put _ =
    ModelTree.apply put HackerNews.NotLoading


tree_HackerNews_Model put value =
    ModelTree.record [ "data", "morePosts", "page", "comments", "openCount" ] (field_HackerNews_Model put value)


field_HackerNews_Model put value i =
    case i of
        0 ->
            tree_HackerNews_HackerNewsState (ModelTree.Put (\x -> ModelTree.apply put { value | data = x })) value.data

        1 ->
            tree_HackerNews_MorePosts (ModelTree.Put (\x -> ModelTree.apply put { value | morePosts = x })) value.morePosts

        2 ->
            ModelTree.opaqueTree "HackerNews.Page" (ModelTree.Put (\x -> ModelTree.apply put { value | page = x })) value.page

        3 ->
            ModelTree.seqDict tree_HackerNews_Types_PostId (\put1 value1 -> ModelTree.fields [ ( "opened", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | opened = x1 })) value1.opened ), ( "state", \() -> tree_HackerNews_CommentsState (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | state = x1 })) value1.state ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | comments = x })) value.comments

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | openCount = x })) value.openCount


tree_HackerNews_MorePosts put value =
    ModelTree.record [ "pages", "state" ] (field_HackerNews_MorePosts put value)


field_HackerNews_MorePosts put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | pages = x })) value.pages

        _ ->
            tree_HackerNews_MorePostsState (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state


tree_HackerNews_MorePostsState put value =
    case value of
        HackerNews.MoreNotLoading ->
            ModelTree.variant "MoreNotLoading" 0 (args_HackerNews_MorePostsState put value) names_HackerNews_MorePostsState (choose_HackerNews_MorePostsState put)

        HackerNews.MoreLoading ->
            ModelTree.variant "MoreLoading" 0 (args_HackerNews_MorePostsState put value) names_HackerNews_MorePostsState (choose_HackerNews_MorePostsState put)

        HackerNews.MoreFailed _ ->
            ModelTree.variant "MoreFailed" 1 (args_HackerNews_MorePostsState put value) names_HackerNews_MorePostsState (choose_HackerNews_MorePostsState put)


args_HackerNews_MorePostsState put value i =
    case value of
        HackerNews.MoreNotLoading ->
            ModelTree.noChild i

        HackerNews.MoreLoading ->
            ModelTree.noChild i

        HackerNews.MoreFailed a0 ->
            tree_Effect_HttpError (ModelTree.Put (\new -> ModelTree.apply put (HackerNews.MoreFailed new))) a0


names_HackerNews_MorePostsState =
    [ "MoreNotLoading"
    , "MoreLoading"
    ]


choose_HackerNews_MorePostsState put i =
    case i of
        0 ->
            ModelTree.apply put HackerNews.MoreNotLoading

        _ ->
            ModelTree.apply put HackerNews.MoreLoading


tree_HackerNews_PostPage put value =
    ModelTree.record [ "post", "text", "comments" ] (field_HackerNews_PostPage put value)


field_HackerNews_PostPage put value i =
    case i of
        0 ->
            ModelTree.maybe tree_HackerNews_Types_Post (ModelTree.Put (\x -> ModelTree.apply put { value | post = x })) value.post

        1 ->
            ModelTree.list tree_HackerNews_Types_Span (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text

        _ ->
            ModelTree.list tree_HackerNews_Types_Comment (ModelTree.Put (\x -> ModelTree.apply put { value | comments = x })) value.comments


tree_HackerNews_Types_Comment put value =
    case value of
        HackerNews.Types.Comment _ ->
            ModelTree.variant "Comment" 1 (args_HackerNews_Types_Comment put value) [] (ModelTree.unchanged put value)


args_HackerNews_Types_Comment put value i =
    case value of
        HackerNews.Types.Comment a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "index", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | index = x1 })) value1.index ), ( "author", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | author = x1 })) value1.author ), ( "date", \() -> ModelTree.maybe ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | date = x1 })) value1.date ), ( "grey", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | grey = x1 })) value1.grey ), ( "content", \() -> ModelTree.list tree_HackerNews_Types_Span (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | content = x1 })) value1.content ), ( "children", \() -> ModelTree.list tree_HackerNews_Types_Comment (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | children = x1 })) value1.children ), ( "descendants", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | descendants = x1 })) value1.descendants ), ( "isExpanded", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | isExpanded = x1 })) value1.isExpanded ) ]) (ModelTree.Put (\new -> ModelTree.apply put (HackerNews.Types.Comment new))) a0


tree_HackerNews_Types_Post put value =
    ModelTree.record [ "id", "title", "url", "site", "points", "author", "age", "comments" ] (field_HackerNews_Types_Post put value)


field_HackerNews_Types_Post put value i =
    case i of
        0 ->
            tree_HackerNews_Types_PostId (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        2 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | url = x })) value.url

        3 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | site = x })) value.site

        4 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | points = x })) value.points

        5 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | author = x })) value.author

        6 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | age = x })) value.age

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | comments = x })) value.comments


tree_HackerNews_Types_PostId put value =
    case value of
        HackerNews.Types.PostId _ ->
            ModelTree.variant "PostId" 1 (args_HackerNews_Types_PostId put value) [] (ModelTree.unchanged put value)


args_HackerNews_Types_PostId put value i =
    case value of
        HackerNews.Types.PostId a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (HackerNews.Types.PostId new))) a0


tree_HackerNews_Types_Span put value =
    ModelTree.record [ "text", "link", "isItalic" ] (field_HackerNews_Types_Span put value)


field_HackerNews_Types_Span put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text

        1 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | link = x })) value.link

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | isItalic = x })) value.isItalic


tree_HackerNews_Types_UiId put value =
    case value of
        HackerNews.Types.PostButton _ ->
            ModelTree.variant "PostButton" 1 (args_HackerNews_Types_UiId put value) names_HackerNews_Types_UiId (choose_HackerNews_Types_UiId put)

        HackerNews.Types.PostsViewport ->
            ModelTree.variant "PostsViewport" 0 (args_HackerNews_Types_UiId put value) names_HackerNews_Types_UiId (choose_HackerNews_Types_UiId put)

        HackerNews.Types.CommentsViewport _ ->
            ModelTree.variant "CommentsViewport" 1 (args_HackerNews_Types_UiId put value) names_HackerNews_Types_UiId (choose_HackerNews_Types_UiId put)

        HackerNews.Types.BackButton ->
            ModelTree.variant "BackButton" 0 (args_HackerNews_Types_UiId put value) names_HackerNews_Types_UiId (choose_HackerNews_Types_UiId put)

        HackerNews.Types.RefreshButton ->
            ModelTree.variant "RefreshButton" 0 (args_HackerNews_Types_UiId put value) names_HackerNews_Types_UiId (choose_HackerNews_Types_UiId put)

        HackerNews.Types.MorePostsButton ->
            ModelTree.variant "MorePostsButton" 0 (args_HackerNews_Types_UiId put value) names_HackerNews_Types_UiId (choose_HackerNews_Types_UiId put)

        HackerNews.Types.CommentToggle _ ->
            ModelTree.variant "CommentToggle" 1 (args_HackerNews_Types_UiId put value) names_HackerNews_Types_UiId (choose_HackerNews_Types_UiId put)

        HackerNews.Types.CommentLink ->
            ModelTree.variant "CommentLink" 0 (args_HackerNews_Types_UiId put value) names_HackerNews_Types_UiId (choose_HackerNews_Types_UiId put)


args_HackerNews_Types_UiId put value i =
    case value of
        HackerNews.Types.PostButton a0 ->
            tree_HackerNews_Types_PostId (ModelTree.Put (\new -> ModelTree.apply put (HackerNews.Types.PostButton new))) a0

        HackerNews.Types.PostsViewport ->
            ModelTree.noChild i

        HackerNews.Types.CommentsViewport a0 ->
            tree_HackerNews_Types_PostId (ModelTree.Put (\new -> ModelTree.apply put (HackerNews.Types.CommentsViewport new))) a0

        HackerNews.Types.BackButton ->
            ModelTree.noChild i

        HackerNews.Types.RefreshButton ->
            ModelTree.noChild i

        HackerNews.Types.MorePostsButton ->
            ModelTree.noChild i

        HackerNews.Types.CommentToggle a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (HackerNews.Types.CommentToggle new))) a0

        HackerNews.Types.CommentLink ->
            ModelTree.noChild i


names_HackerNews_Types_UiId =
    [ "PostsViewport"
    , "BackButton"
    , "RefreshButton"
    , "MorePostsButton"
    , "CommentLink"
    ]


choose_HackerNews_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put HackerNews.Types.PostsViewport

        1 ->
            ModelTree.apply put HackerNews.Types.BackButton

        2 ->
            ModelTree.apply put HackerNews.Types.RefreshButton

        3 ->
            ModelTree.apply put HackerNews.Types.MorePostsButton

        _ ->
            ModelTree.apply put HackerNews.Types.CommentLink


tree_HostMessage_StorageState put value =
    ModelTree.record [ "low", "freeMiB", "notSaving" ] (field_HostMessage_StorageState put value)


field_HostMessage_StorageState put value i =
    case i of
        0 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | low = x })) value.low

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | freeMiB = x })) value.freeMiB

        _ ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | notSaving = x })) value.notSaving


tree_Image_Chunk put value =
    ModelTree.record [ "hash", "pixels" ] (field_Image_Chunk put value)


field_Image_Chunk put value i =
    case i of
        0 ->
            ModelTree.tuple2 ModelTree.int ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | hash = x })) value.hash

        _ ->
            ModelTree.bytes (ModelTree.Put (\x -> ModelTree.apply put { value | pixels = x })) value.pixels


tree_Image_Image put value =
    ModelTree.record [ "across", "chunks" ] (field_Image_Image put value)


field_Image_Image put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | across = x })) value.across

        _ ->
            ModelTree.array tree_Image_Chunk (ModelTree.Put (\x -> ModelTree.apply put { value | chunks = x })) value.chunks


tree_Install_Choice put value =
    case value of
        Install.InstallOn _ _ ->
            ModelTree.variant "InstallOn" 2 (args_Install_Choice put value) [] (ModelTree.unchanged put value)

        Install.UpdateOn _ ->
            ModelTree.variant "UpdateOn" 1 (args_Install_Choice put value) [] (ModelTree.unchanged put value)


args_Install_Choice put value i =
    case value of
        Install.InstallOn a0 a1 ->
            case i of
                0 ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Install.InstallOn new a1))) a0

                _ ->
                    tree_Install_Types_Target (ModelTree.Put (\new -> ModelTree.apply put (Install.InstallOn a0 new))) a1

        Install.UpdateOn a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Install.UpdateOn new))) a0


tree_Install_Model put value =
    ModelTree.record [ "disks", "chosen", "keepData", "confirming", "status" ] (field_Install_Model put value)


field_Install_Model put value i =
    case i of
        0 ->
            ModelTree.maybe (ModelTree.list tree_Install_Types_Disk) (ModelTree.Put (\x -> ModelTree.apply put { value | disks = x })) value.disks

        1 ->
            ModelTree.maybe tree_Install_Choice (ModelTree.Put (\x -> ModelTree.apply put { value | chosen = x })) value.chosen

        2 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | keepData = x })) value.keepData

        3 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | confirming = x })) value.confirming

        _ ->
            ModelTree.maybe tree_Install_Types_Status (ModelTree.Put (\x -> ModelTree.apply put { value | status = x })) value.status


tree_Install_Types_Contents put value =
    case value of
        Install.Types.EfiSystem ->
            ModelTree.variant "EfiSystem" 0 ModelTree.noChild names_Install_Types_Contents (choose_Install_Types_Contents put)

        Install.Types.Ntfs ->
            ModelTree.variant "Ntfs" 0 ModelTree.noChild names_Install_Types_Contents (choose_Install_Types_Contents put)

        Install.Types.BitLocker ->
            ModelTree.variant "BitLocker" 0 ModelTree.noChild names_Install_Types_Contents (choose_Install_Types_Contents put)

        Install.Types.Ext4 ->
            ModelTree.variant "Ext4" 0 ModelTree.noChild names_Install_Types_Contents (choose_Install_Types_Contents put)

        Install.Types.Btrfs ->
            ModelTree.variant "Btrfs" 0 ModelTree.noChild names_Install_Types_Contents (choose_Install_Types_Contents put)

        Install.Types.Fat ->
            ModelTree.variant "Fat" 0 ModelTree.noChild names_Install_Types_Contents (choose_Install_Types_Contents put)

        Install.Types.Swap ->
            ModelTree.variant "Swap" 0 ModelTree.noChild names_Install_Types_Contents (choose_Install_Types_Contents put)

        Install.Types.Luks ->
            ModelTree.variant "Luks" 0 ModelTree.noChild names_Install_Types_Contents (choose_Install_Types_Contents put)

        Install.Types.MicrosoftReserved ->
            ModelTree.variant "MicrosoftReserved" 0 ModelTree.noChild names_Install_Types_Contents (choose_Install_Types_Contents put)

        Install.Types.WindowsRecovery ->
            ModelTree.variant "WindowsRecovery" 0 ModelTree.noChild names_Install_Types_Contents (choose_Install_Types_Contents put)

        Install.Types.ElmOsData ->
            ModelTree.variant "ElmOsData" 0 ModelTree.noChild names_Install_Types_Contents (choose_Install_Types_Contents put)

        Install.Types.ElmOsTools ->
            ModelTree.variant "ElmOsTools" 0 ModelTree.noChild names_Install_Types_Contents (choose_Install_Types_Contents put)

        Install.Types.Empty ->
            ModelTree.variant "Empty" 0 ModelTree.noChild names_Install_Types_Contents (choose_Install_Types_Contents put)

        Install.Types.Other ->
            ModelTree.variant "Other" 0 ModelTree.noChild names_Install_Types_Contents (choose_Install_Types_Contents put)


names_Install_Types_Contents =
    [ "EfiSystem"
    , "Ntfs"
    , "BitLocker"
    , "Ext4"
    , "Btrfs"
    , "Fat"
    , "Swap"
    , "Luks"
    , "MicrosoftReserved"
    , "WindowsRecovery"
    , "ElmOsData"
    , "ElmOsTools"
    , "Empty"
    , "Other"
    ]


choose_Install_Types_Contents put i =
    case i of
        0 ->
            ModelTree.apply put Install.Types.EfiSystem

        1 ->
            ModelTree.apply put Install.Types.Ntfs

        2 ->
            ModelTree.apply put Install.Types.BitLocker

        3 ->
            ModelTree.apply put Install.Types.Ext4

        4 ->
            ModelTree.apply put Install.Types.Btrfs

        5 ->
            ModelTree.apply put Install.Types.Fat

        6 ->
            ModelTree.apply put Install.Types.Swap

        7 ->
            ModelTree.apply put Install.Types.Luks

        8 ->
            ModelTree.apply put Install.Types.MicrosoftReserved

        9 ->
            ModelTree.apply put Install.Types.WindowsRecovery

        10 ->
            ModelTree.apply put Install.Types.ElmOsData

        11 ->
            ModelTree.apply put Install.Types.ElmOsTools

        12 ->
            ModelTree.apply put Install.Types.Empty

        _ ->
            ModelTree.apply put Install.Types.Other


tree_Install_Types_Disk put value =
    ModelTree.record [ "name", "model", "bytes", "usb", "booted", "busy", "installed", "layout", "table", "regions" ] (field_Install_Types_Disk put value)


field_Install_Types_Disk put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | model = x })) value.model

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | bytes = x })) value.bytes

        3 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | usb = x })) value.usb

        4 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | booted = x })) value.booted

        5 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | busy = x })) value.busy

        6 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | installed = x })) value.installed

        7 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | layout = x })) value.layout

        8 ->
            tree_Install_Types_Table (ModelTree.Put (\x -> ModelTree.apply put { value | table = x })) value.table

        _ ->
            ModelTree.list tree_Install_Types_Region (ModelTree.Put (\x -> ModelTree.apply put { value | regions = x })) value.regions


tree_Install_Types_Partition put value =
    ModelTree.record [ "number", "name", "contents" ] (field_Install_Types_Partition put value)


field_Install_Types_Partition put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        _ ->
            tree_Install_Types_Contents (ModelTree.Put (\x -> ModelTree.apply put { value | contents = x })) value.contents


tree_Install_Types_Region put value =
    ModelTree.record [ "start", "bytes", "partition" ] (field_Install_Types_Region put value)


field_Install_Types_Region put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | start = x })) value.start

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | bytes = x })) value.bytes

        _ ->
            ModelTree.maybe tree_Install_Types_Partition (ModelTree.Put (\x -> ModelTree.apply put { value | partition = x })) value.partition


tree_Install_Types_Status put value =
    case value of
        Install.Types.Running _ ->
            ModelTree.variant "Running" 1 (args_Install_Types_Status put value) [] (ModelTree.unchanged put value)

        Install.Types.Failed _ ->
            ModelTree.variant "Failed" 1 (args_Install_Types_Status put value) [] (ModelTree.unchanged put value)

        Install.Types.Installed _ ->
            ModelTree.variant "Installed" 1 (args_Install_Types_Status put value) [] (ModelTree.unchanged put value)


args_Install_Types_Status put value i =
    case value of
        Install.Types.Running a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "step", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | step = x1 })) value1.step ), ( "done", \() -> ModelTree.float (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | done = x1 })) value1.done ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Install.Types.Running new))) a0

        Install.Types.Failed a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "step", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | step = x1 })) value1.step ), ( "message", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | message = x1 })) value1.message ), ( "wrote", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | wrote = x1 })) value1.wrote ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Install.Types.Failed new))) a0

        Install.Types.Installed a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "grub", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | grub = x1 })) value1.grub ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Install.Types.Installed new))) a0


tree_Install_Types_Table put value =
    case value of
        Install.Types.Gpt ->
            ModelTree.variant "Gpt" 0 ModelTree.noChild names_Install_Types_Table (choose_Install_Types_Table put)

        Install.Types.Mbr ->
            ModelTree.variant "Mbr" 0 ModelTree.noChild names_Install_Types_Table (choose_Install_Types_Table put)

        Install.Types.NoTable ->
            ModelTree.variant "NoTable" 0 ModelTree.noChild names_Install_Types_Table (choose_Install_Types_Table put)


names_Install_Types_Table =
    [ "Gpt"
    , "Mbr"
    , "NoTable"
    ]


choose_Install_Types_Table put i =
    case i of
        0 ->
            ModelTree.apply put Install.Types.Gpt

        1 ->
            ModelTree.apply put Install.Types.Mbr

        _ ->
            ModelTree.apply put Install.Types.NoTable


tree_Install_Types_Target put value =
    case value of
        Install.Types.FreeSpace _ ->
            ModelTree.variant "FreeSpace" 1 (args_Install_Types_Target put value) names_Install_Types_Target (choose_Install_Types_Target put)

        Install.Types.InPartition _ ->
            ModelTree.variant "InPartition" 1 (args_Install_Types_Target put value) names_Install_Types_Target (choose_Install_Types_Target put)

        Install.Types.WholeDisk ->
            ModelTree.variant "WholeDisk" 0 (args_Install_Types_Target put value) names_Install_Types_Target (choose_Install_Types_Target put)


args_Install_Types_Target put value i =
    case value of
        Install.Types.FreeSpace a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Install.Types.FreeSpace new))) a0

        Install.Types.InPartition a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Install.Types.InPartition new))) a0

        Install.Types.WholeDisk ->
            ModelTree.noChild i


names_Install_Types_Target =
    [ "WholeDisk"
    ]


choose_Install_Types_Target put _ =
    ModelTree.apply put Install.Types.WholeDisk


tree_Install_Types_UiId put value =
    case value of
        Install.Types.RefreshButton ->
            ModelTree.variant "RefreshButton" 0 (args_Install_Types_UiId put value) names_Install_Types_UiId (choose_Install_Types_UiId put)

        Install.Types.RegionButton _ _ ->
            ModelTree.variant "RegionButton" 2 (args_Install_Types_UiId put value) names_Install_Types_UiId (choose_Install_Types_UiId put)

        Install.Types.WholeDiskButton _ ->
            ModelTree.variant "WholeDiskButton" 1 (args_Install_Types_UiId put value) names_Install_Types_UiId (choose_Install_Types_UiId put)

        Install.Types.UpdateButton _ ->
            ModelTree.variant "UpdateButton" 1 (args_Install_Types_UiId put value) names_Install_Types_UiId (choose_Install_Types_UiId put)

        Install.Types.KeepDataButton ->
            ModelTree.variant "KeepDataButton" 0 (args_Install_Types_UiId put value) names_Install_Types_UiId (choose_Install_Types_UiId put)

        Install.Types.InstallButton ->
            ModelTree.variant "InstallButton" 0 (args_Install_Types_UiId put value) names_Install_Types_UiId (choose_Install_Types_UiId put)

        Install.Types.ConfirmButton ->
            ModelTree.variant "ConfirmButton" 0 (args_Install_Types_UiId put value) names_Install_Types_UiId (choose_Install_Types_UiId put)

        Install.Types.CancelButton ->
            ModelTree.variant "CancelButton" 0 (args_Install_Types_UiId put value) names_Install_Types_UiId (choose_Install_Types_UiId put)

        Install.Types.DoneButton ->
            ModelTree.variant "DoneButton" 0 (args_Install_Types_UiId put value) names_Install_Types_UiId (choose_Install_Types_UiId put)

        Install.Types.RestartButton ->
            ModelTree.variant "RestartButton" 0 (args_Install_Types_UiId put value) names_Install_Types_UiId (choose_Install_Types_UiId put)

        Install.Types.ListViewport ->
            ModelTree.variant "ListViewport" 0 (args_Install_Types_UiId put value) names_Install_Types_UiId (choose_Install_Types_UiId put)


args_Install_Types_UiId put value i =
    case value of
        Install.Types.RefreshButton ->
            ModelTree.noChild i

        Install.Types.RegionButton a0 a1 ->
            case i of
                0 ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Install.Types.RegionButton new a1))) a0

                _ ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Install.Types.RegionButton a0 new))) a1

        Install.Types.WholeDiskButton a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Install.Types.WholeDiskButton new))) a0

        Install.Types.UpdateButton a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Install.Types.UpdateButton new))) a0

        Install.Types.KeepDataButton ->
            ModelTree.noChild i

        Install.Types.InstallButton ->
            ModelTree.noChild i

        Install.Types.ConfirmButton ->
            ModelTree.noChild i

        Install.Types.CancelButton ->
            ModelTree.noChild i

        Install.Types.DoneButton ->
            ModelTree.noChild i

        Install.Types.RestartButton ->
            ModelTree.noChild i

        Install.Types.ListViewport ->
            ModelTree.noChild i


names_Install_Types_UiId =
    [ "RefreshButton"
    , "KeepDataButton"
    , "InstallButton"
    , "ConfirmButton"
    , "CancelButton"
    , "DoneButton"
    , "RestartButton"
    , "ListViewport"
    ]


choose_Install_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Install.Types.RefreshButton

        1 ->
            ModelTree.apply put Install.Types.KeepDataButton

        2 ->
            ModelTree.apply put Install.Types.InstallButton

        3 ->
            ModelTree.apply put Install.Types.ConfirmButton

        4 ->
            ModelTree.apply put Install.Types.CancelButton

        5 ->
            ModelTree.apply put Install.Types.DoneButton

        6 ->
            ModelTree.apply put Install.Types.RestartButton

        _ ->
            ModelTree.apply put Install.Types.ListViewport


tree_Layout_Row put value =
    case value of
        Layout.Top ->
            ModelTree.variant "Top" 0 ModelTree.noChild names_Layout_Row (choose_Layout_Row put)

        Layout.Bottom ->
            ModelTree.variant "Bottom" 0 ModelTree.noChild names_Layout_Row (choose_Layout_Row put)


names_Layout_Row =
    [ "Top"
    , "Bottom"
    ]


choose_Layout_Row put i =
    case i of
        0 ->
            ModelTree.apply put Layout.Top

        _ ->
            ModelTree.apply put Layout.Bottom


tree_Layout_Side put value =
    case value of
        Layout.Left ->
            ModelTree.variant "Left" 0 ModelTree.noChild names_Layout_Side (choose_Layout_Side put)

        Layout.Right ->
            ModelTree.variant "Right" 0 ModelTree.noChild names_Layout_Side (choose_Layout_Side put)


names_Layout_Side =
    [ "Left"
    , "Right"
    ]


choose_Layout_Side put i =
    case i of
        0 ->
            ModelTree.apply put Layout.Left

        _ ->
            ModelTree.apply put Layout.Right


tree_Layout_Slot put value =
    case value of
        Layout.Full ->
            ModelTree.variant "Full" 0 (args_Layout_Slot put value) names_Layout_Slot (choose_Layout_Slot put)

        Layout.Half _ ->
            ModelTree.variant "Half" 1 (args_Layout_Slot put value) names_Layout_Slot (choose_Layout_Slot put)

        Layout.Quarter _ _ ->
            ModelTree.variant "Quarter" 2 (args_Layout_Slot put value) names_Layout_Slot (choose_Layout_Slot put)

        Layout.Eighth _ _ _ ->
            ModelTree.variant "Eighth" 3 (args_Layout_Slot put value) names_Layout_Slot (choose_Layout_Slot put)


args_Layout_Slot put value i =
    case value of
        Layout.Full ->
            ModelTree.noChild i

        Layout.Half a0 ->
            tree_Layout_Side (ModelTree.Put (\new -> ModelTree.apply put (Layout.Half new))) a0

        Layout.Quarter a0 a1 ->
            case i of
                0 ->
                    tree_Layout_Side (ModelTree.Put (\new -> ModelTree.apply put (Layout.Quarter new a1))) a0

                _ ->
                    tree_Layout_Row (ModelTree.Put (\new -> ModelTree.apply put (Layout.Quarter a0 new))) a1

        Layout.Eighth a0 a1 a2 ->
            case i of
                0 ->
                    tree_Layout_Side (ModelTree.Put (\new -> ModelTree.apply put (Layout.Eighth new a1 a2))) a0

                1 ->
                    tree_Layout_Row (ModelTree.Put (\new -> ModelTree.apply put (Layout.Eighth a0 new a2))) a1

                _ ->
                    tree_Layout_Side (ModelTree.Put (\new -> ModelTree.apply put (Layout.Eighth a0 a1 new))) a2


names_Layout_Slot =
    [ "Full"
    ]


choose_Layout_Slot put _ =
    ModelTree.apply put Layout.Full


tree_Main_Model put value =
    ModelTree.record [ "displays", "displaySettings", "appDisplays", "windowSlots", "mouse", "colorIndex", "pressed", "renderer", "stats", "lastFrame", "frameIntervals", "frames", "frameTimings", "lazyCache", "imageCache", "videoStreams", "typeCheck", "typeCheckSaved", "shift", "ctrl", "alt", "capsLock", "lastPressedKeys", "clipboard", "textCursor", "selectingText", "network", "weather", "lastSnapshot", "time", "utcOffsetMinutes", "timeZone", "geoUrl", "weatherUrl", "system", "sleeps", "activeTime", "systemInfo", "bootInfo", "brightness", "volume", "appVolumes", "news", "hackerNews", "email", "webViewer", "asciiCollab", "calculator", "ticTacToe", "paint", "vectorEditor", "editor", "confirmPower", "code", "upgradingTo", "reflashNeeded", "notifications", "uiState", "showUiBorders", "uiSourceMap", "mediaViewer", "install", "git", "modelViewer", "midiViewer", "screenCapture", "media", "savedPictures", "pictureZoom", "filePicker", "testFacts", "testSoundAt", "olderSoundDriver", "startupSound", "lidClosed", "notificationSoundAt", "asyncJobs", "outOfMemory", "memoryLow", "storage", "showAppList", "chess", "bluesky", "blogs", "reddit", "gameBoy", "worldMap", "wikipedia", "music", "spreadsheet", "syncthing", "atChat", "replay", "msgHistory", "auditLog", "calendar", "youTube", "goGame", "doom", "pointerCaptured" ] (field_Main_Model put value)


field_Main_Model put value i =
    case i of
        0 ->
            ModelTree.list tree_Display_Display (ModelTree.Put (\x -> ModelTree.apply put { value | displays = x })) value.displays

        1 ->
            tree_Display_Settings (ModelTree.Put (\x -> ModelTree.apply put { value | displaySettings = x })) value.displaySettings

        2 ->
            ModelTree.seqDict tree_UiId_App ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | appDisplays = x })) value.appDisplays

        3 ->
            ModelTree.seqDict tree_UiId_App tree_Layout_Slot (ModelTree.Put (\x -> ModelTree.apply put { value | windowSlots = x })) value.windowSlots

        4 ->
            tree_Coord_Coord (ModelTree.Put (\x -> ModelTree.apply put { value | mouse = x })) value.mouse

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | colorIndex = x })) value.colorIndex

        6 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | pressed = x })) value.pressed

        7 ->
            ModelTree.maybe tree_SystemInfo_Types_RendererInfo (ModelTree.Put (\x -> ModelTree.apply put { value | renderer = x })) value.renderer

        8 ->
            ModelTree.maybe tree_SystemInfo_Types_SystemStats (ModelTree.Put (\x -> ModelTree.apply put { value | stats = x })) value.stats

        9 ->
            ModelTree.maybe ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | lastFrame = x })) value.lastFrame

        10 ->
            ModelTree.list ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | frameIntervals = x })) value.frameIntervals

        11 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | frames = x })) value.frames

        12 ->
            ModelTree.list tree_SystemInfo_Types_FrameTiming (ModelTree.Put (\x -> ModelTree.apply put { value | frameTimings = x })) value.frameTimings

        13 ->
            ModelTree.opaqueTree "Ui.LazyCache (not saved)" (ModelTree.Put (\x -> ModelTree.apply put { value | lazyCache = x })) value.lazyCache

        14 ->
            ModelTree.opaqueTree "ImageCache.ImageCache (not saved)" (ModelTree.Put (\x -> ModelTree.apply put { value | imageCache = x })) value.imageCache

        15 ->
            ModelTree.opaqueTree "VideoStream.VideoStreams (not saved)" (ModelTree.Put (\x -> ModelTree.apply put { value | videoStreams = x })) value.videoStreams

        16 ->
            ModelTree.opaqueTree "TypeCheck.TypeCheckCache (not saved)" (ModelTree.Put (\x -> ModelTree.apply put { value | typeCheck = x })) value.typeCheck

        17 ->
            ModelTree.maybe tree_TypeCheck_Saved_Saved (ModelTree.Put (\x -> ModelTree.apply put { value | typeCheckSaved = x })) value.typeCheckSaved

        18 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | shift = x })) value.shift

        19 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | ctrl = x })) value.ctrl

        20 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | alt = x })) value.alt

        21 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | capsLock = x })) value.capsLock

        22 ->
            ModelTree.list ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | lastPressedKeys = x })) value.lastPressedKeys

        23 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | clipboard = x })) value.clipboard

        24 ->
            ModelTree.maybe (\put1 value1 -> ModelTree.fields [ ( "display", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | display = x1 })) value1.display ), ( "cursor", \() -> tree_TextCursor_Cursor tree_UiId_UiId (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | cursor = x1 })) value1.cursor ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | textCursor = x })) value.textCursor

        25 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | selectingText = x })) value.selectingText

        26 ->
            tree_Network_Network (ModelTree.Put (\x -> ModelTree.apply put { value | network = x })) value.network

        27 ->
            tree_Weather_WeatherState (ModelTree.Put (\x -> ModelTree.apply put { value | weather = x })) value.weather

        28 ->
            ModelTree.maybe (\put1 value1 -> ModelTree.fields [ ( "bytes", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | bytes = x1 })) value1.bytes ), ( "time", \() -> ModelTree.maybe ModelTree.posix (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | time = x1 })) value1.time ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | lastSnapshot = x })) value.lastSnapshot

        29 ->
            ModelTree.maybe ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | time = x })) value.time

        30 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | utcOffsetMinutes = x })) value.utcOffsetMinutes

        31 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | timeZone = x })) value.timeZone

        32 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | geoUrl = x })) value.geoUrl

        33 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | weatherUrl = x })) value.weatherUrl

        34 ->
            ModelTree.maybe tree_About_Types_SystemInfo (ModelTree.Put (\x -> ModelTree.apply put { value | system = x })) value.system

        35 ->
            tree_SystemInfo_Types_Sleeps (ModelTree.Put (\x -> ModelTree.apply put { value | sleeps = x })) value.sleeps

        36 ->
            ModelTree.opaqueTree "ActiveTime.ActiveTime" (ModelTree.Put (\x -> ModelTree.apply put { value | activeTime = x })) value.activeTime

        37 ->
            tree_SystemInfo_Model (ModelTree.Put (\x -> ModelTree.apply put { value | systemInfo = x })) value.systemInfo

        38 ->
            tree_BootInfo_Model (ModelTree.Put (\x -> ModelTree.apply put { value | bootInfo = x })) value.bootInfo

        39 ->
            tree_Brightness_Model (ModelTree.Put (\x -> ModelTree.apply put { value | brightness = x })) value.brightness

        40 ->
            tree_SoundVolume_Model (ModelTree.Put (\x -> ModelTree.apply put { value | volume = x })) value.volume

        41 ->
            ModelTree.seqDict tree_UiId_App tree_SoundVolume_Model (ModelTree.Put (\x -> ModelTree.apply put { value | appVolumes = x })) value.appVolumes

        42 ->
            tree_News_Types_NewsState (ModelTree.Put (\x -> ModelTree.apply put { value | news = x })) value.news

        43 ->
            tree_HackerNews_Model (ModelTree.Put (\x -> ModelTree.apply put { value | hackerNews = x })) value.hackerNews

        44 ->
            tree_Email_Model (ModelTree.Put (\x -> ModelTree.apply put { value | email = x })) value.email

        45 ->
            tree_WebViewer_Model (ModelTree.Put (\x -> ModelTree.apply put { value | webViewer = x })) value.webViewer

        46 ->
            tree_AsciiCollab_Model (ModelTree.Put (\x -> ModelTree.apply put { value | asciiCollab = x })) value.asciiCollab

        47 ->
            tree_Calculator_Model (ModelTree.Put (\x -> ModelTree.apply put { value | calculator = x })) value.calculator

        48 ->
            tree_TicTacToe_Model (ModelTree.Put (\x -> ModelTree.apply put { value | ticTacToe = x })) value.ticTacToe

        49 ->
            tree_Paint_Model (ModelTree.Put (\x -> ModelTree.apply put { value | paint = x })) value.paint

        50 ->
            tree_VectorEditor_Model (ModelTree.Put (\x -> ModelTree.apply put { value | vectorEditor = x })) value.vectorEditor

        51 ->
            tree_Editor_Model (ModelTree.Put (\x -> ModelTree.apply put { value | editor = x })) value.editor

        52 ->
            ModelTree.maybe (ModelTree.opaqueTree "Main.PowerAction") (ModelTree.Put (\x -> ModelTree.apply put { value | confirmPower = x })) value.confirmPower

        53 ->
            tree_Code_Model (ModelTree.Put (\x -> ModelTree.apply put { value | code = x })) value.code

        54 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | upgradingTo = x })) value.upgradingTo

        55 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | reflashNeeded = x })) value.reflashNeeded

        56 ->
            tree_Notifications_Model (ModelTree.Put (\x -> ModelTree.apply put { value | notifications = x })) value.notifications

        57 ->
            tree_Ui_Model tree_UiId_UiId (ModelTree.Put (\x -> ModelTree.apply put { value | uiState = x })) value.uiState

        58 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | showUiBorders = x })) value.showUiBorders

        59 ->
            ModelTree.maybe (\put1 value1 -> ModelTree.fields [ ( "display", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | display = x1 })) value1.display ), ( "sources", \() -> ModelTree.list tree_Ui_Source (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | sources = x1 })) value1.sources ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | uiSourceMap = x })) value.uiSourceMap

        60 ->
            tree_MediaViewer_Model (ModelTree.Put (\x -> ModelTree.apply put { value | mediaViewer = x })) value.mediaViewer

        61 ->
            tree_Install_Model (ModelTree.Put (\x -> ModelTree.apply put { value | install = x })) value.install

        62 ->
            tree_Git_Types_Model (ModelTree.Put (\x -> ModelTree.apply put { value | git = x })) value.git

        63 ->
            tree_ModelViewer_Model (ModelTree.Put (\x -> ModelTree.apply put { value | modelViewer = x })) value.modelViewer

        64 ->
            tree_MidiViewer_Model (ModelTree.Put (\x -> ModelTree.apply put { value | midiViewer = x })) value.midiViewer

        65 ->
            ModelTree.maybe (ModelTree.opaqueTree "Main.ScreenCapture") (ModelTree.Put (\x -> ModelTree.apply put { value | screenCapture = x })) value.screenCapture

        66 ->
            ModelTree.list tree_MediaViewer_Item (ModelTree.Put (\x -> ModelTree.apply put { value | media = x })) value.media

        67 ->
            tree_SavedPictures_Model (ModelTree.Put (\x -> ModelTree.apply put { value | savedPictures = x })) value.savedPictures

        68 ->
            tree_PictureZoom_Model (ModelTree.Put (\x -> ModelTree.apply put { value | pictureZoom = x })) value.pictureZoom

        69 ->
            tree_FilePicker_Model (ModelTree.Put (\x -> ModelTree.apply put { value | filePicker = x })) value.filePicker

        70 ->
            ModelTree.maybe (ModelTree.list (ModelTree.tuple2 ModelTree.string ModelTree.string)) (ModelTree.Put (\x -> ModelTree.apply put { value | testFacts = x })) value.testFacts

        71 ->
            ModelTree.maybe ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | testSoundAt = x })) value.testSoundAt

        72 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | olderSoundDriver = x })) value.olderSoundDriver

        73 ->
            tree_StartupSound_Model (ModelTree.Put (\x -> ModelTree.apply put { value | startupSound = x })) value.startupSound

        74 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | lidClosed = x })) value.lidClosed

        75 ->
            ModelTree.maybe ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | notificationSoundAt = x })) value.notificationSoundAt

        76 ->
            ModelTree.seqDict ModelTree.string tree_Workers_Job (ModelTree.Put (\x -> ModelTree.apply put { value | asyncJobs = x })) value.asyncJobs

        77 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | outOfMemory = x })) value.outOfMemory

        78 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | memoryLow = x })) value.memoryLow

        79 ->
            tree_HostMessage_StorageState (ModelTree.Put (\x -> ModelTree.apply put { value | storage = x })) value.storage

        80 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | showAppList = x })) value.showAppList

        81 ->
            tree_Chess_Model (ModelTree.Put (\x -> ModelTree.apply put { value | chess = x })) value.chess

        82 ->
            tree_Bluesky_Model (ModelTree.Put (\x -> ModelTree.apply put { value | bluesky = x })) value.bluesky

        83 ->
            tree_Blogs_Model (ModelTree.Put (\x -> ModelTree.apply put { value | blogs = x })) value.blogs

        84 ->
            tree_Reddit_Model (ModelTree.Put (\x -> ModelTree.apply put { value | reddit = x })) value.reddit

        85 ->
            tree_GameBoy_Model (ModelTree.Put (\x -> ModelTree.apply put { value | gameBoy = x })) value.gameBoy

        86 ->
            tree_WorldMap_Model (ModelTree.Put (\x -> ModelTree.apply put { value | worldMap = x })) value.worldMap

        87 ->
            tree_Wikipedia_Model (ModelTree.Put (\x -> ModelTree.apply put { value | wikipedia = x })) value.wikipedia

        88 ->
            tree_Music_Model (ModelTree.Put (\x -> ModelTree.apply put { value | music = x })) value.music

        89 ->
            tree_Spreadsheet_Model (ModelTree.Put (\x -> ModelTree.apply put { value | spreadsheet = x })) value.spreadsheet

        90 ->
            tree_Syncthing_Model (ModelTree.Put (\x -> ModelTree.apply put { value | syncthing = x })) value.syncthing

        91 ->
            tree_AtChat_Model (ModelTree.Put (\x -> ModelTree.apply put { value | atChat = x })) value.atChat

        92 ->
            tree_Replay_Model (ModelTree.Put (\x -> ModelTree.apply put { value | replay = x })) value.replay

        93 ->
            ModelTree.opaqueTree "MsgHistory.MsgHistory (not saved)" (ModelTree.Put (\x -> ModelTree.apply put { value | msgHistory = x })) value.msgHistory

        94 ->
            ModelTree.opaqueTree "AuditLog.AuditLog" (ModelTree.Put (\x -> ModelTree.apply put { value | auditLog = x })) value.auditLog

        95 ->
            tree_Calendar_Model (ModelTree.Put (\x -> ModelTree.apply put { value | calendar = x })) value.calendar

        96 ->
            tree_YouTube_Model (ModelTree.Put (\x -> ModelTree.apply put { value | youTube = x })) value.youTube

        97 ->
            tree_GoGame_Model (ModelTree.Put (\x -> ModelTree.apply put { value | goGame = x })) value.goGame

        98 ->
            tree_Doom_Model (ModelTree.Put (\x -> ModelTree.apply put { value | doom = x })) value.doom

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | pointerCaptured = x })) value.pointerCaptured


tree_MediaViewer_Item put value =
    case value of
        MediaViewer.Recording _ ->
            ModelTree.variant "Recording" 1 (args_MediaViewer_Item put value) [] (ModelTree.unchanged put value)

        MediaViewer.SavedPicture _ ->
            ModelTree.variant "SavedPicture" 1 (args_MediaViewer_Item put value) [] (ModelTree.unchanged put value)

        MediaViewer.Video _ ->
            ModelTree.variant "Video" 1 (args_MediaViewer_Item put value) [] (ModelTree.unchanged put value)


args_MediaViewer_Item put value i =
    case value of
        MediaViewer.Recording a0 ->
            ModelTree.largeData tree_Ui_ScreenRecording (ModelTree.Put (\new -> ModelTree.apply put (MediaViewer.Recording new))) a0

        MediaViewer.SavedPicture a0 ->
            tree_SavedPictures_SavedPicture (ModelTree.Put (\new -> ModelTree.apply put (MediaViewer.SavedPicture new))) a0

        MediaViewer.Video a0 ->
            tree_MediaViewer_Videos_Video (ModelTree.Put (\new -> ModelTree.apply put (MediaViewer.Video new))) a0


tree_MediaViewer_Model put value =
    ModelTree.record [ "selected", "zoom", "offset", "isFit", "dragging", "deleting", "position", "playingSince", "leftOff", "videos" ] (field_MediaViewer_Model put value)


field_MediaViewer_Model put value i =
    case i of
        0 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | selected = x })) value.selected

        1 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | zoom = x })) value.zoom

        2 ->
            ModelTree.tuple2 ModelTree.float ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | offset = x })) value.offset

        3 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | isFit = x })) value.isFit

        4 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | dragging = x })) value.dragging

        5 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | deleting = x })) value.deleting

        6 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | position = x })) value.position

        7 ->
            ModelTree.maybe ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | playingSince = x })) value.playingSince

        8 ->
            ModelTree.seqDict (ModelTree.opaqueTree "VideoFile.FileId.FileId") ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | leftOff = x })) value.leftOff

        _ ->
            tree_MediaViewer_Videos_Model (ModelTree.Put (\x -> ModelTree.apply put { value | videos = x })) value.videos


tree_MediaViewer_Types_UiId put value =
    case value of
        MediaViewer.Types.PreviewList ->
            ModelTree.variant "PreviewList" 0 (args_MediaViewer_Types_UiId put value) names_MediaViewer_Types_UiId (choose_MediaViewer_Types_UiId put)

        MediaViewer.Types.Preview _ ->
            ModelTree.variant "Preview" 1 (args_MediaViewer_Types_UiId put value) names_MediaViewer_Types_UiId (choose_MediaViewer_Types_UiId put)

        MediaViewer.Types.ImageArea ->
            ModelTree.variant "ImageArea" 0 (args_MediaViewer_Types_UiId put value) names_MediaViewer_Types_UiId (choose_MediaViewer_Types_UiId put)

        MediaViewer.Types.ZoomInButton ->
            ModelTree.variant "ZoomInButton" 0 (args_MediaViewer_Types_UiId put value) names_MediaViewer_Types_UiId (choose_MediaViewer_Types_UiId put)

        MediaViewer.Types.ZoomOutButton ->
            ModelTree.variant "ZoomOutButton" 0 (args_MediaViewer_Types_UiId put value) names_MediaViewer_Types_UiId (choose_MediaViewer_Types_UiId put)

        MediaViewer.Types.ActualSizeButton ->
            ModelTree.variant "ActualSizeButton" 0 (args_MediaViewer_Types_UiId put value) names_MediaViewer_Types_UiId (choose_MediaViewer_Types_UiId put)

        MediaViewer.Types.FitButton ->
            ModelTree.variant "FitButton" 0 (args_MediaViewer_Types_UiId put value) names_MediaViewer_Types_UiId (choose_MediaViewer_Types_UiId put)

        MediaViewer.Types.DeleteButton ->
            ModelTree.variant "DeleteButton" 0 (args_MediaViewer_Types_UiId put value) names_MediaViewer_Types_UiId (choose_MediaViewer_Types_UiId put)

        MediaViewer.Types.PlayButton ->
            ModelTree.variant "PlayButton" 0 (args_MediaViewer_Types_UiId put value) names_MediaViewer_Types_UiId (choose_MediaViewer_Types_UiId put)

        MediaViewer.Types.SeekBar ->
            ModelTree.variant "SeekBar" 0 (args_MediaViewer_Types_UiId put value) names_MediaViewer_Types_UiId (choose_MediaViewer_Types_UiId put)

        MediaViewer.Types.DetailsViewport ->
            ModelTree.variant "DetailsViewport" 0 (args_MediaViewer_Types_UiId put value) names_MediaViewer_Types_UiId (choose_MediaViewer_Types_UiId put)

        MediaViewer.Types.MapButton ->
            ModelTree.variant "MapButton" 0 (args_MediaViewer_Types_UiId put value) names_MediaViewer_Types_UiId (choose_MediaViewer_Types_UiId put)

        MediaViewer.Types.AddVideoButton ->
            ModelTree.variant "AddVideoButton" 0 (args_MediaViewer_Types_UiId put value) names_MediaViewer_Types_UiId (choose_MediaViewer_Types_UiId put)

        MediaViewer.Types.AddressInput ->
            ModelTree.variant "AddressInput" 0 (args_MediaViewer_Types_UiId put value) names_MediaViewer_Types_UiId (choose_MediaViewer_Types_UiId put)

        MediaViewer.Types.AddButton ->
            ModelTree.variant "AddButton" 0 (args_MediaViewer_Types_UiId put value) names_MediaViewer_Types_UiId (choose_MediaViewer_Types_UiId put)

        MediaViewer.Types.FilmButton _ ->
            ModelTree.variant "FilmButton" 1 (args_MediaViewer_Types_UiId put value) names_MediaViewer_Types_UiId (choose_MediaViewer_Types_UiId put)


args_MediaViewer_Types_UiId put value i =
    case value of
        MediaViewer.Types.PreviewList ->
            ModelTree.noChild i

        MediaViewer.Types.Preview a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (MediaViewer.Types.Preview new))) a0

        MediaViewer.Types.ImageArea ->
            ModelTree.noChild i

        MediaViewer.Types.ZoomInButton ->
            ModelTree.noChild i

        MediaViewer.Types.ZoomOutButton ->
            ModelTree.noChild i

        MediaViewer.Types.ActualSizeButton ->
            ModelTree.noChild i

        MediaViewer.Types.FitButton ->
            ModelTree.noChild i

        MediaViewer.Types.DeleteButton ->
            ModelTree.noChild i

        MediaViewer.Types.PlayButton ->
            ModelTree.noChild i

        MediaViewer.Types.SeekBar ->
            ModelTree.noChild i

        MediaViewer.Types.DetailsViewport ->
            ModelTree.noChild i

        MediaViewer.Types.MapButton ->
            ModelTree.noChild i

        MediaViewer.Types.AddVideoButton ->
            ModelTree.noChild i

        MediaViewer.Types.AddressInput ->
            ModelTree.noChild i

        MediaViewer.Types.AddButton ->
            ModelTree.noChild i

        MediaViewer.Types.FilmButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (MediaViewer.Types.FilmButton new))) a0


names_MediaViewer_Types_UiId =
    [ "PreviewList"
    , "ImageArea"
    , "ZoomInButton"
    , "ZoomOutButton"
    , "ActualSizeButton"
    , "FitButton"
    , "DeleteButton"
    , "PlayButton"
    , "SeekBar"
    , "DetailsViewport"
    , "MapButton"
    , "AddVideoButton"
    , "AddressInput"
    , "AddButton"
    ]


choose_MediaViewer_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put MediaViewer.Types.PreviewList

        1 ->
            ModelTree.apply put MediaViewer.Types.ImageArea

        2 ->
            ModelTree.apply put MediaViewer.Types.ZoomInButton

        3 ->
            ModelTree.apply put MediaViewer.Types.ZoomOutButton

        4 ->
            ModelTree.apply put MediaViewer.Types.ActualSizeButton

        5 ->
            ModelTree.apply put MediaViewer.Types.FitButton

        6 ->
            ModelTree.apply put MediaViewer.Types.DeleteButton

        7 ->
            ModelTree.apply put MediaViewer.Types.PlayButton

        8 ->
            ModelTree.apply put MediaViewer.Types.SeekBar

        9 ->
            ModelTree.apply put MediaViewer.Types.DetailsViewport

        10 ->
            ModelTree.apply put MediaViewer.Types.MapButton

        11 ->
            ModelTree.apply put MediaViewer.Types.AddVideoButton

        12 ->
            ModelTree.apply put MediaViewer.Types.AddressInput

        _ ->
            ModelTree.apply put MediaViewer.Types.AddButton


tree_MediaViewer_Videos_Download put value =
    ModelTree.record [ "number", "title", "url" ] (field_MediaViewer_Videos_Download put value)


field_MediaViewer_Videos_Download put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | url = x })) value.url


tree_MediaViewer_Videos_Model put value =
    ModelTree.record [ "isOpen", "address", "downloads", "requests", "error" ] (field_MediaViewer_Videos_Model put value)


field_MediaViewer_Videos_Model put value i =
    case i of
        0 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | isOpen = x })) value.isOpen

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address

        2 ->
            ModelTree.list tree_MediaViewer_Videos_Download (ModelTree.Put (\x -> ModelTree.apply put { value | downloads = x })) value.downloads

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | requests = x })) value.requests

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | error = x })) value.error


tree_MediaViewer_Videos_Video put value =
    ModelTree.record [ "title", "url", "file" ] (field_MediaViewer_Videos_Video put value)


field_MediaViewer_Videos_Video put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | url = x })) value.url

        _ ->
            ModelTree.opaqueTree "VideoFile.VideoFile" (ModelTree.Put (\x -> ModelTree.apply put { value | file = x })) value.file


tree_MidiViewer_HeldNote put value =
    ModelTree.record [ "device", "channel", "note", "velocity", "start" ] (field_MidiViewer_HeldNote put value)


field_MidiViewer_HeldNote put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | device = x })) value.device

        1 ->
            tree_MidiViewer_Midi_Channel (ModelTree.Put (\x -> ModelTree.apply put { value | channel = x })) value.channel

        2 ->
            tree_MidiViewer_Midi_Note (ModelTree.Put (\x -> ModelTree.apply put { value | note = x })) value.note

        3 ->
            tree_MidiViewer_Midi_Velocity (ModelTree.Put (\x -> ModelTree.apply put { value | velocity = x })) value.velocity

        _ ->
            ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | start = x })) value.start


tree_MidiViewer_Model put value =
    ModelTree.record [ "devices", "parsers", "held", "played", "lastEvent", "lastBytes", "song", "muted", "tempoPercent", "delayMs", "songList" ] (field_MidiViewer_Model put value)


field_MidiViewer_Model put value i =
    case i of
        0 ->
            ModelTree.list tree_MidiViewer_Types_Device (ModelTree.Put (\x -> ModelTree.apply put { value | devices = x })) value.devices

        1 ->
            ModelTree.list (ModelTree.tuple2 ModelTree.int tree_MidiViewer_Midi_Parser) (ModelTree.Put (\x -> ModelTree.apply put { value | parsers = x })) value.parsers

        2 ->
            ModelTree.list tree_MidiViewer_HeldNote (ModelTree.Put (\x -> ModelTree.apply put { value | held = x })) value.held

        3 ->
            ModelTree.list tree_MidiViewer_PlayedNote (ModelTree.Put (\x -> ModelTree.apply put { value | played = x })) value.played

        4 ->
            ModelTree.maybe tree_MidiViewer_Midi_MidiEvent (ModelTree.Put (\x -> ModelTree.apply put { value | lastEvent = x })) value.lastEvent

        5 ->
            ModelTree.list ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | lastBytes = x })) value.lastBytes

        6 ->
            ModelTree.maybe tree_MidiViewer_Song (ModelTree.Put (\x -> ModelTree.apply put { value | song = x })) value.song

        7 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | muted = x })) value.muted

        8 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | tempoPercent = x })) value.tempoPercent

        9 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | delayMs = x })) value.delayMs

        _ ->
            ModelTree.maybe tree_MidiViewer_SongList (ModelTree.Put (\x -> ModelTree.apply put { value | songList = x })) value.songList


tree_MidiViewer_PlayedNote put value =
    ModelTree.record [ "channel", "note", "velocity", "start", "end" ] (field_MidiViewer_PlayedNote put value)


field_MidiViewer_PlayedNote put value i =
    case i of
        0 ->
            tree_MidiViewer_Midi_Channel (ModelTree.Put (\x -> ModelTree.apply put { value | channel = x })) value.channel

        1 ->
            tree_MidiViewer_Midi_Note (ModelTree.Put (\x -> ModelTree.apply put { value | note = x })) value.note

        2 ->
            tree_MidiViewer_Midi_Velocity (ModelTree.Put (\x -> ModelTree.apply put { value | velocity = x })) value.velocity

        3 ->
            ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | start = x })) value.start

        _ ->
            ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | end = x })) value.end


tree_MidiViewer_Song put value =
    ModelTree.record [ "name", "song", "position", "playingSince", "tempoPercent", "startPoint" ] (field_MidiViewer_Song put value)


field_MidiViewer_Song put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        1 ->
            tree_MidiViewer_MidiFile_Song (ModelTree.Put (\x -> ModelTree.apply put { value | song = x })) value.song

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | position = x })) value.position

        3 ->
            ModelTree.maybe ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | playingSince = x })) value.playingSince

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | tempoPercent = x })) value.tempoPercent

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | startPoint = x })) value.startPoint


tree_MidiViewer_SongList put value =
    ModelTree.record [ "problem" ] (field_MidiViewer_SongList put value)


field_MidiViewer_SongList put value _ =
    ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | problem = x })) value.problem


tree_MidiViewer_Midi_Channel put value =
    ModelTree.int put value


tree_MidiViewer_Midi_MidiEvent put value =
    case value of
        MidiViewer.Midi.NoteOn _ _ _ ->
            ModelTree.variant "NoteOn" 3 (args_MidiViewer_Midi_MidiEvent put value) [] (ModelTree.unchanged put value)

        MidiViewer.Midi.NoteOff _ _ _ ->
            ModelTree.variant "NoteOff" 3 (args_MidiViewer_Midi_MidiEvent put value) [] (ModelTree.unchanged put value)

        MidiViewer.Midi.NoteAfterTouch _ _ _ ->
            ModelTree.variant "NoteAfterTouch" 3 (args_MidiViewer_Midi_MidiEvent put value) [] (ModelTree.unchanged put value)

        MidiViewer.Midi.ControlChange _ _ _ ->
            ModelTree.variant "ControlChange" 3 (args_MidiViewer_Midi_MidiEvent put value) [] (ModelTree.unchanged put value)

        MidiViewer.Midi.ProgramChange _ _ ->
            ModelTree.variant "ProgramChange" 2 (args_MidiViewer_Midi_MidiEvent put value) [] (ModelTree.unchanged put value)

        MidiViewer.Midi.ChannelAfterTouch _ _ ->
            ModelTree.variant "ChannelAfterTouch" 2 (args_MidiViewer_Midi_MidiEvent put value) [] (ModelTree.unchanged put value)

        MidiViewer.Midi.PitchBend _ _ ->
            ModelTree.variant "PitchBend" 2 (args_MidiViewer_Midi_MidiEvent put value) [] (ModelTree.unchanged put value)

        MidiViewer.Midi.SysEx _ ->
            ModelTree.variant "SysEx" 1 (args_MidiViewer_Midi_MidiEvent put value) [] (ModelTree.unchanged put value)


args_MidiViewer_Midi_MidiEvent put value i =
    case value of
        MidiViewer.Midi.NoteOn a0 a1 a2 ->
            case i of
                0 ->
                    tree_MidiViewer_Midi_Channel (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.NoteOn new a1 a2))) a0

                1 ->
                    tree_MidiViewer_Midi_Note (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.NoteOn a0 new a2))) a1

                _ ->
                    tree_MidiViewer_Midi_Velocity (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.NoteOn a0 a1 new))) a2

        MidiViewer.Midi.NoteOff a0 a1 a2 ->
            case i of
                0 ->
                    tree_MidiViewer_Midi_Channel (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.NoteOff new a1 a2))) a0

                1 ->
                    tree_MidiViewer_Midi_Note (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.NoteOff a0 new a2))) a1

                _ ->
                    tree_MidiViewer_Midi_Velocity (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.NoteOff a0 a1 new))) a2

        MidiViewer.Midi.NoteAfterTouch a0 a1 a2 ->
            case i of
                0 ->
                    tree_MidiViewer_Midi_Channel (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.NoteAfterTouch new a1 a2))) a0

                1 ->
                    tree_MidiViewer_Midi_Note (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.NoteAfterTouch a0 new a2))) a1

                _ ->
                    tree_MidiViewer_Midi_Velocity (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.NoteAfterTouch a0 a1 new))) a2

        MidiViewer.Midi.ControlChange a0 a1 a2 ->
            case i of
                0 ->
                    tree_MidiViewer_Midi_Channel (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.ControlChange new a1 a2))) a0

                1 ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.ControlChange a0 new a2))) a1

                _ ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.ControlChange a0 a1 new))) a2

        MidiViewer.Midi.ProgramChange a0 a1 ->
            case i of
                0 ->
                    tree_MidiViewer_Midi_Channel (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.ProgramChange new a1))) a0

                _ ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.ProgramChange a0 new))) a1

        MidiViewer.Midi.ChannelAfterTouch a0 a1 ->
            case i of
                0 ->
                    tree_MidiViewer_Midi_Channel (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.ChannelAfterTouch new a1))) a0

                _ ->
                    tree_MidiViewer_Midi_Velocity (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.ChannelAfterTouch a0 new))) a1

        MidiViewer.Midi.PitchBend a0 a1 ->
            case i of
                0 ->
                    tree_MidiViewer_Midi_Channel (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.PitchBend new a1))) a0

                _ ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.PitchBend a0 new))) a1

        MidiViewer.Midi.SysEx a0 ->
            ModelTree.list ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Midi.SysEx new))) a0


tree_MidiViewer_Midi_Note put value =
    ModelTree.int put value


tree_MidiViewer_Midi_Parser put value =
    ModelTree.record [ "status", "data", "sysEx", "maybeData" ] (field_MidiViewer_Midi_Parser put value)


field_MidiViewer_Midi_Parser put value i =
    case i of
        0 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | status = x })) value.status

        1 ->
            ModelTree.list ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | data = x })) value.data

        2 ->
            ModelTree.maybe (ModelTree.list ModelTree.int) (ModelTree.Put (\x -> ModelTree.apply put { value | sysEx = x })) value.sysEx

        _ ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | maybeData = x })) value.maybeData


tree_MidiViewer_Midi_Velocity put value =
    ModelTree.int put value


tree_MidiViewer_MidiFile_Song put value =
    ModelTree.record [ "notes", "durationMs" ] (field_MidiViewer_MidiFile_Song put value)


field_MidiViewer_MidiFile_Song put value i =
    case i of
        0 ->
            ModelTree.list tree_MidiViewer_MidiFile_SongNote (ModelTree.Put (\x -> ModelTree.apply put { value | notes = x })) value.notes

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | durationMs = x })) value.durationMs


tree_MidiViewer_MidiFile_SongNote put value =
    ModelTree.record [ "channel", "note", "velocity", "startMs", "endMs" ] (field_MidiViewer_MidiFile_SongNote put value)


field_MidiViewer_MidiFile_SongNote put value i =
    case i of
        0 ->
            tree_MidiViewer_Midi_Channel (ModelTree.Put (\x -> ModelTree.apply put { value | channel = x })) value.channel

        1 ->
            tree_MidiViewer_Midi_Note (ModelTree.Put (\x -> ModelTree.apply put { value | note = x })) value.note

        2 ->
            tree_MidiViewer_Midi_Velocity (ModelTree.Put (\x -> ModelTree.apply put { value | velocity = x })) value.velocity

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | startMs = x })) value.startMs

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | endMs = x })) value.endMs


tree_MidiViewer_Types_Device put value =
    ModelTree.record [ "id", "name" ] (field_MidiViewer_Types_Device put value)


field_MidiViewer_Types_Device put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name


tree_MidiViewer_Types_UiId put value =
    case value of
        MidiViewer.Types.ClearButton ->
            ModelTree.variant "ClearButton" 0 (args_MidiViewer_Types_UiId put value) names_MidiViewer_Types_UiId (choose_MidiViewer_Types_UiId put)

        MidiViewer.Types.PlayButton ->
            ModelTree.variant "PlayButton" 0 (args_MidiViewer_Types_UiId put value) names_MidiViewer_Types_UiId (choose_MidiViewer_Types_UiId put)

        MidiViewer.Types.ToStartButton ->
            ModelTree.variant "ToStartButton" 0 (args_MidiViewer_Types_UiId put value) names_MidiViewer_Types_UiId (choose_MidiViewer_Types_UiId put)

        MidiViewer.Types.SetStartButton ->
            ModelTree.variant "SetStartButton" 0 (args_MidiViewer_Types_UiId put value) names_MidiViewer_Types_UiId (choose_MidiViewer_Types_UiId put)

        MidiViewer.Types.BackButton ->
            ModelTree.variant "BackButton" 0 (args_MidiViewer_Types_UiId put value) names_MidiViewer_Types_UiId (choose_MidiViewer_Types_UiId put)

        MidiViewer.Types.ForwardButton ->
            ModelTree.variant "ForwardButton" 0 (args_MidiViewer_Types_UiId put value) names_MidiViewer_Types_UiId (choose_MidiViewer_Types_UiId put)

        MidiViewer.Types.MuteButton ->
            ModelTree.variant "MuteButton" 0 (args_MidiViewer_Types_UiId put value) names_MidiViewer_Types_UiId (choose_MidiViewer_Types_UiId put)

        MidiViewer.Types.SongsButton ->
            ModelTree.variant "SongsButton" 0 (args_MidiViewer_Types_UiId put value) names_MidiViewer_Types_UiId (choose_MidiViewer_Types_UiId put)

        MidiViewer.Types.CancelButton ->
            ModelTree.variant "CancelButton" 0 (args_MidiViewer_Types_UiId put value) names_MidiViewer_Types_UiId (choose_MidiViewer_Types_UiId put)

        MidiViewer.Types.BuiltInSong _ ->
            ModelTree.variant "BuiltInSong" 1 (args_MidiViewer_Types_UiId put value) names_MidiViewer_Types_UiId (choose_MidiViewer_Types_UiId put)

        MidiViewer.Types.RollArea ->
            ModelTree.variant "RollArea" 0 (args_MidiViewer_Types_UiId put value) names_MidiViewer_Types_UiId (choose_MidiViewer_Types_UiId put)

        MidiViewer.Types.TempoInput ->
            ModelTree.variant "TempoInput" 0 (args_MidiViewer_Types_UiId put value) names_MidiViewer_Types_UiId (choose_MidiViewer_Types_UiId put)

        MidiViewer.Types.DelayInput ->
            ModelTree.variant "DelayInput" 0 (args_MidiViewer_Types_UiId put value) names_MidiViewer_Types_UiId (choose_MidiViewer_Types_UiId put)

        MidiViewer.Types.SeekBar ->
            ModelTree.variant "SeekBar" 0 (args_MidiViewer_Types_UiId put value) names_MidiViewer_Types_UiId (choose_MidiViewer_Types_UiId put)

        MidiViewer.Types.SearchBox ->
            ModelTree.variant "SearchBox" 0 (args_MidiViewer_Types_UiId put value) names_MidiViewer_Types_UiId (choose_MidiViewer_Types_UiId put)

        MidiViewer.Types.SearchButton ->
            ModelTree.variant "SearchButton" 0 (args_MidiViewer_Types_UiId put value) names_MidiViewer_Types_UiId (choose_MidiViewer_Types_UiId put)

        MidiViewer.Types.SyncButton ->
            ModelTree.variant "SyncButton" 0 (args_MidiViewer_Types_UiId put value) names_MidiViewer_Types_UiId (choose_MidiViewer_Types_UiId put)


args_MidiViewer_Types_UiId put value i =
    case value of
        MidiViewer.Types.ClearButton ->
            ModelTree.noChild i

        MidiViewer.Types.PlayButton ->
            ModelTree.noChild i

        MidiViewer.Types.ToStartButton ->
            ModelTree.noChild i

        MidiViewer.Types.SetStartButton ->
            ModelTree.noChild i

        MidiViewer.Types.BackButton ->
            ModelTree.noChild i

        MidiViewer.Types.ForwardButton ->
            ModelTree.noChild i

        MidiViewer.Types.MuteButton ->
            ModelTree.noChild i

        MidiViewer.Types.SongsButton ->
            ModelTree.noChild i

        MidiViewer.Types.CancelButton ->
            ModelTree.noChild i

        MidiViewer.Types.BuiltInSong a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (MidiViewer.Types.BuiltInSong new))) a0

        MidiViewer.Types.RollArea ->
            ModelTree.noChild i

        MidiViewer.Types.TempoInput ->
            ModelTree.noChild i

        MidiViewer.Types.DelayInput ->
            ModelTree.noChild i

        MidiViewer.Types.SeekBar ->
            ModelTree.noChild i

        MidiViewer.Types.SearchBox ->
            ModelTree.noChild i

        MidiViewer.Types.SearchButton ->
            ModelTree.noChild i

        MidiViewer.Types.SyncButton ->
            ModelTree.noChild i


names_MidiViewer_Types_UiId =
    [ "ClearButton"
    , "PlayButton"
    , "ToStartButton"
    , "SetStartButton"
    , "BackButton"
    , "ForwardButton"
    , "MuteButton"
    , "SongsButton"
    , "CancelButton"
    , "RollArea"
    , "TempoInput"
    , "DelayInput"
    , "SeekBar"
    , "SearchBox"
    , "SearchButton"
    , "SyncButton"
    ]


choose_MidiViewer_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put MidiViewer.Types.ClearButton

        1 ->
            ModelTree.apply put MidiViewer.Types.PlayButton

        2 ->
            ModelTree.apply put MidiViewer.Types.ToStartButton

        3 ->
            ModelTree.apply put MidiViewer.Types.SetStartButton

        4 ->
            ModelTree.apply put MidiViewer.Types.BackButton

        5 ->
            ModelTree.apply put MidiViewer.Types.ForwardButton

        6 ->
            ModelTree.apply put MidiViewer.Types.MuteButton

        7 ->
            ModelTree.apply put MidiViewer.Types.SongsButton

        8 ->
            ModelTree.apply put MidiViewer.Types.CancelButton

        9 ->
            ModelTree.apply put MidiViewer.Types.RollArea

        10 ->
            ModelTree.apply put MidiViewer.Types.TempoInput

        11 ->
            ModelTree.apply put MidiViewer.Types.DelayInput

        12 ->
            ModelTree.apply put MidiViewer.Types.SeekBar

        13 ->
            ModelTree.apply put MidiViewer.Types.SearchBox

        14 ->
            ModelTree.apply put MidiViewer.Types.SearchButton

        _ ->
            ModelTree.apply put MidiViewer.Types.SyncButton


tree_ModelViewer_Model put value =
    ModelTree.record [ "expanded", "editing" ] (field_ModelViewer_Model put value)


field_ModelViewer_Model put value i =
    case i of
        0 ->
            ModelTree.set (ModelTree.list ModelTree.int) (ModelTree.Put (\x -> ModelTree.apply put { value | expanded = x })) value.expanded

        _ ->
            ModelTree.maybe (\put1 value1 -> ModelTree.fields [ ( "path", \() -> ModelTree.list ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | path = x1 })) value1.path ), ( "refused", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | refused = x1 })) value1.refused ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | editing = x })) value.editing


tree_ModelViewer_Types_UiId put value =
    case value of
        ModelViewer.Types.ListViewport ->
            ModelTree.variant "ListViewport" 0 (args_ModelViewer_Types_UiId put value) names_ModelViewer_Types_UiId (choose_ModelViewer_Types_UiId put)

        ModelViewer.Types.Row _ ->
            ModelTree.variant "Row" 1 (args_ModelViewer_Types_UiId put value) names_ModelViewer_Types_UiId (choose_ModelViewer_Types_UiId put)

        ModelViewer.Types.Choice _ _ ->
            ModelTree.variant "Choice" 2 (args_ModelViewer_Types_UiId put value) names_ModelViewer_Types_UiId (choose_ModelViewer_Types_UiId put)

        ModelViewer.Types.EditInput ->
            ModelTree.variant "EditInput" 0 (args_ModelViewer_Types_UiId put value) names_ModelViewer_Types_UiId (choose_ModelViewer_Types_UiId put)

        ModelViewer.Types.CloseAllButton ->
            ModelTree.variant "CloseAllButton" 0 (args_ModelViewer_Types_UiId put value) names_ModelViewer_Types_UiId (choose_ModelViewer_Types_UiId put)

        ModelViewer.Types.SaveButton ->
            ModelTree.variant "SaveButton" 0 (args_ModelViewer_Types_UiId put value) names_ModelViewer_Types_UiId (choose_ModelViewer_Types_UiId put)

        ModelViewer.Types.CancelButton ->
            ModelTree.variant "CancelButton" 0 (args_ModelViewer_Types_UiId put value) names_ModelViewer_Types_UiId (choose_ModelViewer_Types_UiId put)


args_ModelViewer_Types_UiId put value i =
    case value of
        ModelViewer.Types.ListViewport ->
            ModelTree.noChild i

        ModelViewer.Types.Row a0 ->
            ModelTree.list ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (ModelViewer.Types.Row new))) a0

        ModelViewer.Types.Choice a0 a1 ->
            case i of
                0 ->
                    ModelTree.list ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (ModelViewer.Types.Choice new a1))) a0

                _ ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (ModelViewer.Types.Choice a0 new))) a1

        ModelViewer.Types.EditInput ->
            ModelTree.noChild i

        ModelViewer.Types.CloseAllButton ->
            ModelTree.noChild i

        ModelViewer.Types.SaveButton ->
            ModelTree.noChild i

        ModelViewer.Types.CancelButton ->
            ModelTree.noChild i


names_ModelViewer_Types_UiId =
    [ "ListViewport"
    , "EditInput"
    , "CloseAllButton"
    , "SaveButton"
    , "CancelButton"
    ]


choose_ModelViewer_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put ModelViewer.Types.ListViewport

        1 ->
            ModelTree.apply put ModelViewer.Types.EditInput

        2 ->
            ModelTree.apply put ModelViewer.Types.CloseAllButton

        3 ->
            ModelTree.apply put ModelViewer.Types.SaveButton

        _ ->
            ModelTree.apply put ModelViewer.Types.CancelButton


tree_Music_Download put value =
    ModelTree.record [ "number", "title", "artist", "licence", "url" ] (field_Music_Download put value)


field_Music_Download put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | artist = x })) value.artist

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | licence = x })) value.licence

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | url = x })) value.url


tree_Music_Model put value =
    ModelTree.record [ "songs", "playback", "screen", "address", "search", "albums", "album", "downloads", "requests", "loading", "error", "removing" ] (field_Music_Model put value)


field_Music_Model put value i =
    case i of
        0 ->
            ModelTree.list tree_Music_Song (ModelTree.Put (\x -> ModelTree.apply put { value | songs = x })) value.songs

        1 ->
            ModelTree.maybe tree_Music_Playback (ModelTree.Put (\x -> ModelTree.apply put { value | playback = x })) value.playback

        2 ->
            ModelTree.opaqueTree "Music.Screen" (ModelTree.Put (\x -> ModelTree.apply put { value | screen = x })) value.screen

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address

        4 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | search = x })) value.search

        5 ->
            ModelTree.list tree_Music_Archive_Album (ModelTree.Put (\x -> ModelTree.apply put { value | albums = x })) value.albums

        6 ->
            ModelTree.maybe (\put1 value1 -> ModelTree.fields [ ( "album", \() -> tree_Music_Archive_Album (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | album = x1 })) value1.album ), ( "tracks", \() -> ModelTree.list tree_Music_Archive_Track (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | tracks = x1 })) value1.tracks ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | album = x })) value.album

        7 ->
            ModelTree.list tree_Music_Download (ModelTree.Put (\x -> ModelTree.apply put { value | downloads = x })) value.downloads

        8 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | requests = x })) value.requests

        9 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | loading = x })) value.loading

        10 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | error = x })) value.error

        _ ->
            ModelTree.maybe (ModelTree.opaqueTree "Music.SongId.SongId") (ModelTree.Put (\x -> ModelTree.apply put { value | removing = x })) value.removing


tree_Music_Playback put value =
    ModelTree.record [ "from", "position", "since" ] (field_Music_Playback put value)


field_Music_Playback put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Music.SongId.SongId" (ModelTree.Put (\x -> ModelTree.apply put { value | from = x })) value.from

        1 ->
            ModelTree.quantity ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | position = x })) value.position

        _ ->
            ModelTree.maybe ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | since = x })) value.since


tree_Music_Song put value =
    ModelTree.record [ "id", "title", "artist", "licence", "url", "file" ] (field_Music_Song put value)


field_Music_Song put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Music.SongId.SongId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | artist = x })) value.artist

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | licence = x })) value.licence

        4 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | url = x })) value.url

        _ ->
            ModelTree.opaqueTree "AudioFile.AudioFile" (ModelTree.Put (\x -> ModelTree.apply put { value | file = x })) value.file


tree_Music_Archive_Album put value =
    ModelTree.record [ "identifier", "title", "artist", "licence" ] (field_Music_Archive_Album put value)


field_Music_Archive_Album put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | identifier = x })) value.identifier

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | artist = x })) value.artist

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | licence = x })) value.licence


tree_Music_Archive_Track put value =
    ModelTree.record [ "title", "artist", "url" ] (field_Music_Archive_Track put value)


field_Music_Archive_Track put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | artist = x })) value.artist

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | url = x })) value.url


tree_Music_Types_UiId put value =
    case value of
        Music.Types.LibraryButton ->
            ModelTree.variant "LibraryButton" 0 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)

        Music.Types.FindButton ->
            ModelTree.variant "FindButton" 0 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)

        Music.Types.AddressInput ->
            ModelTree.variant "AddressInput" 0 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)

        Music.Types.AddButton ->
            ModelTree.variant "AddButton" 0 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)

        Music.Types.PreviousButton ->
            ModelTree.variant "PreviousButton" 0 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)

        Music.Types.PlayButton ->
            ModelTree.variant "PlayButton" 0 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)

        Music.Types.NextButton ->
            ModelTree.variant "NextButton" 0 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)

        Music.Types.SeekBar ->
            ModelTree.variant "SeekBar" 0 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)

        Music.Types.LibraryViewport ->
            ModelTree.variant "LibraryViewport" 0 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)

        Music.Types.SongButton _ ->
            ModelTree.variant "SongButton" 1 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)

        Music.Types.RemoveButton _ ->
            ModelTree.variant "RemoveButton" 1 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)

        Music.Types.SearchInput ->
            ModelTree.variant "SearchInput" 0 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)

        Music.Types.SearchButton ->
            ModelTree.variant "SearchButton" 0 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)

        Music.Types.BackButton ->
            ModelTree.variant "BackButton" 0 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)

        Music.Types.FindViewport ->
            ModelTree.variant "FindViewport" 0 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)

        Music.Types.AlbumButton _ ->
            ModelTree.variant "AlbumButton" 1 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)

        Music.Types.TrackButton _ ->
            ModelTree.variant "TrackButton" 1 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)

        Music.Types.AddAllButton ->
            ModelTree.variant "AddAllButton" 0 (args_Music_Types_UiId put value) names_Music_Types_UiId (choose_Music_Types_UiId put)


args_Music_Types_UiId put value i =
    case value of
        Music.Types.LibraryButton ->
            ModelTree.noChild i

        Music.Types.FindButton ->
            ModelTree.noChild i

        Music.Types.AddressInput ->
            ModelTree.noChild i

        Music.Types.AddButton ->
            ModelTree.noChild i

        Music.Types.PreviousButton ->
            ModelTree.noChild i

        Music.Types.PlayButton ->
            ModelTree.noChild i

        Music.Types.NextButton ->
            ModelTree.noChild i

        Music.Types.SeekBar ->
            ModelTree.noChild i

        Music.Types.LibraryViewport ->
            ModelTree.noChild i

        Music.Types.SongButton a0 ->
            ModelTree.opaqueTree "Music.SongId.SongId" (ModelTree.Put (\new -> ModelTree.apply put (Music.Types.SongButton new))) a0

        Music.Types.RemoveButton a0 ->
            ModelTree.opaqueTree "Music.SongId.SongId" (ModelTree.Put (\new -> ModelTree.apply put (Music.Types.RemoveButton new))) a0

        Music.Types.SearchInput ->
            ModelTree.noChild i

        Music.Types.SearchButton ->
            ModelTree.noChild i

        Music.Types.BackButton ->
            ModelTree.noChild i

        Music.Types.FindViewport ->
            ModelTree.noChild i

        Music.Types.AlbumButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Music.Types.AlbumButton new))) a0

        Music.Types.TrackButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Music.Types.TrackButton new))) a0

        Music.Types.AddAllButton ->
            ModelTree.noChild i


names_Music_Types_UiId =
    [ "LibraryButton"
    , "FindButton"
    , "AddressInput"
    , "AddButton"
    , "PreviousButton"
    , "PlayButton"
    , "NextButton"
    , "SeekBar"
    , "LibraryViewport"
    , "SearchInput"
    , "SearchButton"
    , "BackButton"
    , "FindViewport"
    , "AddAllButton"
    ]


choose_Music_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Music.Types.LibraryButton

        1 ->
            ModelTree.apply put Music.Types.FindButton

        2 ->
            ModelTree.apply put Music.Types.AddressInput

        3 ->
            ModelTree.apply put Music.Types.AddButton

        4 ->
            ModelTree.apply put Music.Types.PreviousButton

        5 ->
            ModelTree.apply put Music.Types.PlayButton

        6 ->
            ModelTree.apply put Music.Types.NextButton

        7 ->
            ModelTree.apply put Music.Types.SeekBar

        8 ->
            ModelTree.apply put Music.Types.LibraryViewport

        9 ->
            ModelTree.apply put Music.Types.SearchInput

        10 ->
            ModelTree.apply put Music.Types.SearchButton

        11 ->
            ModelTree.apply put Music.Types.BackButton

        12 ->
            ModelTree.apply put Music.Types.FindViewport

        _ ->
            ModelTree.apply put Music.Types.AddAllButton


tree_Network_Network put value =
    ModelTree.record [ "wifiDevice", "networks", "scanning", "wifiStatus", "wired", "selected", "savedWifiPasswords", "showPassword" ] (field_Network_Network put value)


field_Network_Network put value i =
    case i of
        0 ->
            tree_Network_WifiDevice (ModelTree.Put (\x -> ModelTree.apply put { value | wifiDevice = x })) value.wifiDevice

        1 ->
            ModelTree.list tree_Network_WifiNetwork (ModelTree.Put (\x -> ModelTree.apply put { value | networks = x })) value.networks

        2 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | scanning = x })) value.scanning

        3 ->
            tree_Network_WifiStatus (ModelTree.Put (\x -> ModelTree.apply put { value | wifiStatus = x })) value.wifiStatus

        4 ->
            ModelTree.list tree_Network_WiredLink (ModelTree.Put (\x -> ModelTree.apply put { value | wired = x })) value.wired

        5 ->
            ModelTree.maybe tree_Network_WifiNetwork (ModelTree.Put (\x -> ModelTree.apply put { value | selected = x })) value.selected

        6 ->
            ModelTree.seqDict (ModelTree.opaqueTree "Network.Types.Ssid") (ModelTree.opaqueTree "Network.Wpa2Password.Wpa2Password") (ModelTree.Put (\x -> ModelTree.apply put { value | savedWifiPasswords = x })) value.savedWifiPasswords

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | showPassword = x })) value.showPassword


tree_Network_WifiDevice put value =
    case value of
        Network.Unknown ->
            ModelTree.variant "Unknown" 0 (args_Network_WifiDevice put value) names_Network_WifiDevice (choose_Network_WifiDevice put)

        Network.NoCard ->
            ModelTree.variant "NoCard" 0 (args_Network_WifiDevice put value) names_Network_WifiDevice (choose_Network_WifiDevice put)

        Network.Card _ ->
            ModelTree.variant "Card" 1 (args_Network_WifiDevice put value) names_Network_WifiDevice (choose_Network_WifiDevice put)


args_Network_WifiDevice put value i =
    case value of
        Network.Unknown ->
            ModelTree.noChild i

        Network.NoCard ->
            ModelTree.noChild i

        Network.Card a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Network.Card new))) a0


names_Network_WifiDevice =
    [ "Unknown"
    , "NoCard"
    ]


choose_Network_WifiDevice put i =
    case i of
        0 ->
            ModelTree.apply put Network.Unknown

        _ ->
            ModelTree.apply put Network.NoCard


tree_Network_WifiNetwork put value =
    ModelTree.record [ "ssid", "signal", "security" ] (field_Network_WifiNetwork put value)


field_Network_WifiNetwork put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Network.Types.Ssid" (ModelTree.Put (\x -> ModelTree.apply put { value | ssid = x })) value.ssid

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | signal = x })) value.signal

        _ ->
            tree_Network_WifiSecurity (ModelTree.Put (\x -> ModelTree.apply put { value | security = x })) value.security


tree_Network_WifiSecurity put value =
    case value of
        Network.Open ->
            ModelTree.variant "Open" 0 ModelTree.noChild names_Network_WifiSecurity (choose_Network_WifiSecurity put)

        Network.Wpa ->
            ModelTree.variant "Wpa" 0 ModelTree.noChild names_Network_WifiSecurity (choose_Network_WifiSecurity put)

        Network.Enterprise ->
            ModelTree.variant "Enterprise" 0 ModelTree.noChild names_Network_WifiSecurity (choose_Network_WifiSecurity put)

        Network.Wep ->
            ModelTree.variant "Wep" 0 ModelTree.noChild names_Network_WifiSecurity (choose_Network_WifiSecurity put)

        Network.Wpa3 ->
            ModelTree.variant "Wpa3" 0 ModelTree.noChild names_Network_WifiSecurity (choose_Network_WifiSecurity put)


names_Network_WifiSecurity =
    [ "Open"
    , "Wpa"
    , "Enterprise"
    , "Wep"
    , "Wpa3"
    ]


choose_Network_WifiSecurity put i =
    case i of
        0 ->
            ModelTree.apply put Network.Open

        1 ->
            ModelTree.apply put Network.Wpa

        2 ->
            ModelTree.apply put Network.Enterprise

        3 ->
            ModelTree.apply put Network.Wep

        _ ->
            ModelTree.apply put Network.Wpa3


tree_Network_WifiState put value =
    case value of
        Network.Idle ->
            ModelTree.variant "Idle" 0 ModelTree.noChild names_Network_WifiState (choose_Network_WifiState put)

        Network.DisconnectedByUser ->
            ModelTree.variant "DisconnectedByUser" 0 ModelTree.noChild names_Network_WifiState (choose_Network_WifiState put)

        Network.Connecting ->
            ModelTree.variant "Connecting" 0 ModelTree.noChild names_Network_WifiState (choose_Network_WifiState put)

        Network.Dhcp ->
            ModelTree.variant "Dhcp" 0 ModelTree.noChild names_Network_WifiState (choose_Network_WifiState put)

        Network.Connected ->
            ModelTree.variant "Connected" 0 ModelTree.noChild names_Network_WifiState (choose_Network_WifiState put)

        Network.Failed ->
            ModelTree.variant "Failed" 0 ModelTree.noChild names_Network_WifiState (choose_Network_WifiState put)


names_Network_WifiState =
    [ "Idle"
    , "DisconnectedByUser"
    , "Connecting"
    , "Dhcp"
    , "Connected"
    , "Failed"
    ]


choose_Network_WifiState put i =
    case i of
        0 ->
            ModelTree.apply put Network.Idle

        1 ->
            ModelTree.apply put Network.DisconnectedByUser

        2 ->
            ModelTree.apply put Network.Connecting

        3 ->
            ModelTree.apply put Network.Dhcp

        4 ->
            ModelTree.apply put Network.Connected

        _ ->
            ModelTree.apply put Network.Failed


tree_Network_WifiStatus put value =
    ModelTree.record [ "state", "ssid", "ip", "error" ] (field_Network_WifiStatus put value)


field_Network_WifiStatus put value i =
    case i of
        0 ->
            tree_Network_WifiState (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state

        1 ->
            ModelTree.opaqueTree "Network.Types.Ssid" (ModelTree.Put (\x -> ModelTree.apply put { value | ssid = x })) value.ssid

        2 ->
            ModelTree.maybe (ModelTree.opaqueTree "Network.Ipv4.Ipv4") (ModelTree.Put (\x -> ModelTree.apply put { value | ip = x })) value.ip

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | error = x })) value.error


tree_Network_WiredLink put value =
    ModelTree.record [ "name", "state", "ip" ] (field_Network_WiredLink put value)


field_Network_WiredLink put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        1 ->
            tree_Network_WiredState (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state

        _ ->
            ModelTree.maybe (ModelTree.opaqueTree "Network.Ipv4.Ipv4") (ModelTree.Put (\x -> ModelTree.apply put { value | ip = x })) value.ip


tree_Network_WiredState put value =
    case value of
        Network.WiredNoCable ->
            ModelTree.variant "WiredNoCable" 0 ModelTree.noChild names_Network_WiredState (choose_Network_WiredState put)

        Network.WiredDhcp ->
            ModelTree.variant "WiredDhcp" 0 ModelTree.noChild names_Network_WiredState (choose_Network_WiredState put)

        Network.WiredConnected ->
            ModelTree.variant "WiredConnected" 0 ModelTree.noChild names_Network_WiredState (choose_Network_WiredState put)

        Network.WiredFailed ->
            ModelTree.variant "WiredFailed" 0 ModelTree.noChild names_Network_WiredState (choose_Network_WiredState put)


names_Network_WiredState =
    [ "WiredNoCable"
    , "WiredDhcp"
    , "WiredConnected"
    , "WiredFailed"
    ]


choose_Network_WiredState put i =
    case i of
        0 ->
            ModelTree.apply put Network.WiredNoCable

        1 ->
            ModelTree.apply put Network.WiredDhcp

        2 ->
            ModelTree.apply put Network.WiredConnected

        _ ->
            ModelTree.apply put Network.WiredFailed


tree_Network_Types_UiId put value =
    case value of
        Network.Types.RefreshButton ->
            ModelTree.variant "RefreshButton" 0 (args_Network_Types_UiId put value) names_Network_Types_UiId (choose_Network_Types_UiId put)

        Network.Types.NetworkButton _ ->
            ModelTree.variant "NetworkButton" 1 (args_Network_Types_UiId put value) names_Network_Types_UiId (choose_Network_Types_UiId put)

        Network.Types.PasswordInput ->
            ModelTree.variant "PasswordInput" 0 (args_Network_Types_UiId put value) names_Network_Types_UiId (choose_Network_Types_UiId put)

        Network.Types.ShowPasswordButton ->
            ModelTree.variant "ShowPasswordButton" 0 (args_Network_Types_UiId put value) names_Network_Types_UiId (choose_Network_Types_UiId put)

        Network.Types.ConnectButton ->
            ModelTree.variant "ConnectButton" 0 (args_Network_Types_UiId put value) names_Network_Types_UiId (choose_Network_Types_UiId put)

        Network.Types.DisconnectButton ->
            ModelTree.variant "DisconnectButton" 0 (args_Network_Types_UiId put value) names_Network_Types_UiId (choose_Network_Types_UiId put)

        Network.Types.ForgetButton ->
            ModelTree.variant "ForgetButton" 0 (args_Network_Types_UiId put value) names_Network_Types_UiId (choose_Network_Types_UiId put)

        Network.Types.NetworkListViewport ->
            ModelTree.variant "NetworkListViewport" 0 (args_Network_Types_UiId put value) names_Network_Types_UiId (choose_Network_Types_UiId put)


args_Network_Types_UiId put value i =
    case value of
        Network.Types.RefreshButton ->
            ModelTree.noChild i

        Network.Types.NetworkButton a0 ->
            ModelTree.opaqueTree "Network.Types.Ssid" (ModelTree.Put (\new -> ModelTree.apply put (Network.Types.NetworkButton new))) a0

        Network.Types.PasswordInput ->
            ModelTree.noChild i

        Network.Types.ShowPasswordButton ->
            ModelTree.noChild i

        Network.Types.ConnectButton ->
            ModelTree.noChild i

        Network.Types.DisconnectButton ->
            ModelTree.noChild i

        Network.Types.ForgetButton ->
            ModelTree.noChild i

        Network.Types.NetworkListViewport ->
            ModelTree.noChild i


names_Network_Types_UiId =
    [ "RefreshButton"
    , "PasswordInput"
    , "ShowPasswordButton"
    , "ConnectButton"
    , "DisconnectButton"
    , "ForgetButton"
    , "NetworkListViewport"
    ]


choose_Network_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Network.Types.RefreshButton

        1 ->
            ModelTree.apply put Network.Types.PasswordInput

        2 ->
            ModelTree.apply put Network.Types.ShowPasswordButton

        3 ->
            ModelTree.apply put Network.Types.ConnectButton

        4 ->
            ModelTree.apply put Network.Types.DisconnectButton

        5 ->
            ModelTree.apply put Network.Types.ForgetButton

        _ ->
            ModelTree.apply put Network.Types.NetworkListViewport


tree_News_Types_Day put value =
    ModelTree.record [ "date", "topics" ] (field_News_Types_Day put value)


field_News_Types_Day put value i =
    case i of
        0 ->
            ModelTree.date (ModelTree.Put (\x -> ModelTree.apply put { value | date = x })) value.date

        _ ->
            ModelTree.list tree_News_Types_Topic (ModelTree.Put (\x -> ModelTree.apply put { value | topics = x })) value.topics


tree_News_Types_Emphasis put value =
    case value of
        News.Types.ToggleItalic ->
            ModelTree.variant "ToggleItalic" 0 ModelTree.noChild names_News_Types_Emphasis (choose_News_Types_Emphasis put)

        News.Types.ToggleBold ->
            ModelTree.variant "ToggleBold" 0 ModelTree.noChild names_News_Types_Emphasis (choose_News_Types_Emphasis put)

        News.Types.ToggleBoldItalic ->
            ModelTree.variant "ToggleBoldItalic" 0 ModelTree.noChild names_News_Types_Emphasis (choose_News_Types_Emphasis put)


names_News_Types_Emphasis =
    [ "ToggleItalic"
    , "ToggleBold"
    , "ToggleBoldItalic"
    ]


choose_News_Types_Emphasis put i =
    case i of
        0 ->
            ModelTree.apply put News.Types.ToggleItalic

        1 ->
            ModelTree.apply put News.Types.ToggleBold

        _ ->
            ModelTree.apply put News.Types.ToggleBoldItalic


tree_News_Types_Inline put value =
    case value of
        News.Types.Text _ ->
            ModelTree.variant "Text" 1 (args_News_Types_Inline put value) [] (ModelTree.unchanged put value)

        News.Types.WikiLink _ ->
            ModelTree.variant "WikiLink" 1 (args_News_Types_Inline put value) [] (ModelTree.unchanged put value)

        News.Types.ExternalLink _ ->
            ModelTree.variant "ExternalLink" 1 (args_News_Types_Inline put value) [] (ModelTree.unchanged put value)

        News.Types.Toggle _ ->
            ModelTree.variant "Toggle" 1 (args_News_Types_Inline put value) [] (ModelTree.unchanged put value)


args_News_Types_Inline put value i =
    case value of
        News.Types.Text a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (News.Types.Text new))) a0

        News.Types.WikiLink a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "article", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | article = x1 })) value1.article ), ( "label", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | label = x1 })) value1.label ) ]) (ModelTree.Put (\new -> ModelTree.apply put (News.Types.WikiLink new))) a0

        News.Types.ExternalLink a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "url", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | url = x1 })) value1.url ), ( "label", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | label = x1 })) value1.label ) ]) (ModelTree.Put (\new -> ModelTree.apply put (News.Types.ExternalLink new))) a0

        News.Types.Toggle a0 ->
            tree_News_Types_Emphasis (ModelTree.Put (\new -> ModelTree.apply put (News.Types.Toggle new))) a0


tree_News_Types_Item put value =
    case value of
        News.Types.Item _ ->
            ModelTree.variant "Item" 1 (args_News_Types_Item put value) [] (ModelTree.unchanged put value)


args_News_Types_Item put value i =
    case value of
        News.Types.Item a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "content", \() -> ModelTree.list tree_News_Types_Inline (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | content = x1 })) value1.content ), ( "children", \() -> ModelTree.list tree_News_Types_Item (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | children = x1 })) value1.children ) ]) (ModelTree.Put (\new -> ModelTree.apply put (News.Types.Item new))) a0


tree_News_Types_NewsState put value =
    case value of
        News.Types.NewsNotRequested ->
            ModelTree.variant "NewsNotRequested" 0 (args_News_Types_NewsState put value) names_News_Types_NewsState (choose_News_Types_NewsState put)

        News.Types.LoadingNews _ ->
            ModelTree.variant "LoadingNews" 1 (args_News_Types_NewsState put value) names_News_Types_NewsState (choose_News_Types_NewsState put)

        News.Types.LoadedNews _ ->
            ModelTree.variant "LoadedNews" 1 (args_News_Types_NewsState put value) names_News_Types_NewsState (choose_News_Types_NewsState put)

        News.Types.NewsFailed _ ->
            ModelTree.variant "NewsFailed" 1 (args_News_Types_NewsState put value) names_News_Types_NewsState (choose_News_Types_NewsState put)


args_News_Types_NewsState put value i =
    case value of
        News.Types.NewsNotRequested ->
            ModelTree.noChild i

        News.Types.LoadingNews a0 ->
            ModelTree.maybe (ModelTree.list tree_News_Types_Day) (ModelTree.Put (\new -> ModelTree.apply put (News.Types.LoadingNews new))) a0

        News.Types.LoadedNews a0 ->
            ModelTree.list tree_News_Types_Day (ModelTree.Put (\new -> ModelTree.apply put (News.Types.LoadedNews new))) a0

        News.Types.NewsFailed a0 ->
            tree_Effect_HttpError (ModelTree.Put (\new -> ModelTree.apply put (News.Types.NewsFailed new))) a0


names_News_Types_NewsState =
    [ "NewsNotRequested"
    ]


choose_News_Types_NewsState put _ =
    ModelTree.apply put News.Types.NewsNotRequested


tree_News_Types_Topic put value =
    ModelTree.record [ "heading", "items" ] (field_News_Types_Topic put value)


field_News_Types_Topic put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | heading = x })) value.heading

        _ ->
            ModelTree.list tree_News_Types_Item (ModelTree.Put (\x -> ModelTree.apply put { value | items = x })) value.items


tree_News_Types_UiId put value =
    case value of
        News.Types.Viewport ->
            ModelTree.variant "Viewport" 0 ModelTree.noChild names_News_Types_UiId (choose_News_Types_UiId put)


names_News_Types_UiId =
    [ "Viewport"
    ]


choose_News_Types_UiId put _ =
    ModelTree.apply put News.Types.Viewport


tree_Nonempty_Nonempty tree_a put value =
    case value of
        Nonempty.Nonempty _ _ ->
            ModelTree.variant "Nonempty" 2 (args_Nonempty_Nonempty tree_a put value) [] (ModelTree.unchanged put value)


args_Nonempty_Nonempty tree_a put value i =
    case value of
        Nonempty.Nonempty a0 a1 ->
            case i of
                0 ->
                    tree_a (ModelTree.Put (\new -> ModelTree.apply put (Nonempty.Nonempty new a1))) a0

                _ ->
                    ModelTree.list tree_a (ModelTree.Put (\new -> ModelTree.apply put (Nonempty.Nonempty a0 new))) a1


tree_NonemptyString_NonemptyString put value =
    case value of
        NonemptyString.NonemptyString _ _ ->
            ModelTree.variant "NonemptyString" 2 (args_NonemptyString_NonemptyString put value) [] (ModelTree.unchanged put value)


args_NonemptyString_NonemptyString put value i =
    case value of
        NonemptyString.NonemptyString a0 a1 ->
            case i of
                0 ->
                    ModelTree.char (ModelTree.Put (\new -> ModelTree.apply put (NonemptyString.NonemptyString new a1))) a0

                _ ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (NonemptyString.NonemptyString a0 new))) a1


tree_Notifications_Model put value =
    ModelTree.list tree_Notifications_Notification put value


tree_Notifications_Notification put value =
    ModelTree.record [ "text", "timeLeft" ] (field_Notifications_Notification put value)


field_Notifications_Notification put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text

        _ ->
            ModelTree.maybe (ModelTree.quantity ModelTree.float) (ModelTree.Put (\x -> ModelTree.apply put { value | timeLeft = x })) value.timeLeft


tree_OneOrGreater_OneOrGreater put value =
    case value of
        OneOrGreater.OneOrGreater _ ->
            ModelTree.variant "OneOrGreater" 1 (args_OneOrGreater_OneOrGreater put value) [] (ModelTree.unchanged put value)


args_OneOrGreater_OneOrGreater put value i =
    case value of
        OneOrGreater.OneOrGreater a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (OneOrGreater.OneOrGreater new))) a0


tree_Opus_Decoder put value =
    ModelTree.record [ "history", "bandEnergy", "lastEnergy", "lastEnergy2", "postfilterPeriod", "postfilterGain", "postfilterTapset", "postfilterPeriodOld", "postfilterGainOld", "postfilterTapsetOld", "deemphasis", "seed" ] (field_Opus_Decoder put value)


field_Opus_Decoder put value i =
    case i of
        0 ->
            ModelTree.array ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | history = x })) value.history

        1 ->
            ModelTree.array ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | bandEnergy = x })) value.bandEnergy

        2 ->
            ModelTree.array ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | lastEnergy = x })) value.lastEnergy

        3 ->
            ModelTree.array ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | lastEnergy2 = x })) value.lastEnergy2

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | postfilterPeriod = x })) value.postfilterPeriod

        5 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | postfilterGain = x })) value.postfilterGain

        6 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | postfilterTapset = x })) value.postfilterTapset

        7 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | postfilterPeriodOld = x })) value.postfilterPeriodOld

        8 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | postfilterGainOld = x })) value.postfilterGainOld

        9 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | postfilterTapsetOld = x })) value.postfilterTapsetOld

        10 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | deemphasis = x })) value.deemphasis

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | seed = x })) value.seed


tree_Paint_Canvas put value =
    ModelTree.record [ "width", "height", "chunks" ] (field_Paint_Canvas put value)


field_Paint_Canvas put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | width = x })) value.width

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | height = x })) value.height

        _ ->
            ModelTree.array (ModelTree.tuple2 ModelTree.int ModelTree.int) (ModelTree.Put (\x -> ModelTree.apply put { value | chunks = x })) value.chunks


tree_Paint_Model put value =
    ModelTree.record [ "canvas", "color", "space", "channels", "pickingColor", "brush", "tool", "dithering", "ditherLevel", "undoable", "redoable", "saved", "picking", "deleting", "pixels", "stroke", "lastPoint", "zoom", "offset", "panning" ] (field_Paint_Model put value)


field_Paint_Model put value i =
    case i of
        0 ->
            tree_Paint_Canvas (ModelTree.Put (\x -> ModelTree.apply put { value | canvas = x })) value.canvas

        1 ->
            ModelTree.opaqueTree "Color.Color" (ModelTree.Put (\x -> ModelTree.apply put { value | color = x })) value.color

        2 ->
            tree_Paint_Types_Space (ModelTree.Put (\x -> ModelTree.apply put { value | space = x })) value.space

        3 ->
            ModelTree.tuple3 ModelTree.float ModelTree.float ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | channels = x })) value.channels

        4 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | pickingColor = x })) value.pickingColor

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | brush = x })) value.brush

        6 ->
            tree_Paint_Types_Tool (ModelTree.Put (\x -> ModelTree.apply put { value | tool = x })) value.tool

        7 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | dithering = x })) value.dithering

        8 ->
            tree_OneOrGreater_OneOrGreater (ModelTree.Put (\x -> ModelTree.apply put { value | ditherLevel = x })) value.ditherLevel

        9 ->
            ModelTree.list tree_Paint_Canvas (ModelTree.Put (\x -> ModelTree.apply put { value | undoable = x })) value.undoable

        10 ->
            ModelTree.list tree_Paint_Canvas (ModelTree.Put (\x -> ModelTree.apply put { value | redoable = x })) value.redoable

        11 ->
            ModelTree.list tree_Paint_Saved (ModelTree.Put (\x -> ModelTree.apply put { value | saved = x })) value.saved

        12 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | picking = x })) value.picking

        13 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | deleting = x })) value.deleting

        14 ->
            ModelTree.dict (ModelTree.tuple2 ModelTree.int ModelTree.int) ModelTree.bytes (ModelTree.Put (\x -> ModelTree.apply put { value | pixels = x })) value.pixels

        15 ->
            ModelTree.maybe tree_Paint_Stroke (ModelTree.Put (\x -> ModelTree.apply put { value | stroke = x })) value.stroke

        16 ->
            ModelTree.maybe (ModelTree.tuple2 ModelTree.int ModelTree.int) (ModelTree.Put (\x -> ModelTree.apply put { value | lastPoint = x })) value.lastPoint

        17 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | zoom = x })) value.zoom

        18 ->
            ModelTree.tuple2 ModelTree.float ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | offset = x })) value.offset

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | panning = x })) value.panning


tree_Paint_Saved put value =
    tree_Drawing_Saved put value


tree_Paint_Stroke put value =
    ModelTree.record [ "at", "exact", "target", "filled" ] (field_Paint_Stroke put value)


field_Paint_Stroke put value i =
    case i of
        0 ->
            ModelTree.tuple2 ModelTree.int ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | at = x })) value.at

        1 ->
            ModelTree.tuple2 ModelTree.float ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | exact = x })) value.exact

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | target = x })) value.target

        _ ->
            ModelTree.set ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | filled = x })) value.filled


tree_Paint_Types_Space put value =
    case value of
        Paint.Types.Rgb ->
            ModelTree.variant "Rgb" 0 ModelTree.noChild names_Paint_Types_Space (choose_Paint_Types_Space put)

        Paint.Types.Hsl ->
            ModelTree.variant "Hsl" 0 ModelTree.noChild names_Paint_Types_Space (choose_Paint_Types_Space put)

        Paint.Types.Hsv ->
            ModelTree.variant "Hsv" 0 ModelTree.noChild names_Paint_Types_Space (choose_Paint_Types_Space put)

        Paint.Types.Lab ->
            ModelTree.variant "Lab" 0 ModelTree.noChild names_Paint_Types_Space (choose_Paint_Types_Space put)


names_Paint_Types_Space =
    [ "Rgb"
    , "Hsl"
    , "Hsv"
    , "Lab"
    ]


choose_Paint_Types_Space put i =
    case i of
        0 ->
            ModelTree.apply put Paint.Types.Rgb

        1 ->
            ModelTree.apply put Paint.Types.Hsl

        2 ->
            ModelTree.apply put Paint.Types.Hsv

        _ ->
            ModelTree.apply put Paint.Types.Lab


tree_Paint_Types_Tool put value =
    case value of
        Paint.Types.Pen ->
            ModelTree.variant "Pen" 0 ModelTree.noChild names_Paint_Types_Tool (choose_Paint_Types_Tool put)

        Paint.Types.Fill ->
            ModelTree.variant "Fill" 0 ModelTree.noChild names_Paint_Types_Tool (choose_Paint_Types_Tool put)


names_Paint_Types_Tool =
    [ "Pen"
    , "Fill"
    ]


choose_Paint_Types_Tool put i =
    case i of
        0 ->
            ModelTree.apply put Paint.Types.Pen

        _ ->
            ModelTree.apply put Paint.Types.Fill


tree_Paint_Types_UiId put value =
    case value of
        Paint.Types.ClearButton ->
            ModelTree.variant "ClearButton" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.UndoButton ->
            ModelTree.variant "UndoButton" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.RedoButton ->
            ModelTree.variant "RedoButton" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.Canvas ->
            ModelTree.variant "Canvas" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.ColorButton _ ->
            ModelTree.variant "ColorButton" 1 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.TransparentButton ->
            ModelTree.variant "TransparentButton" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.BrushButton _ ->
            ModelTree.variant "BrushButton" 1 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.ToolButton _ ->
            ModelTree.variant "ToolButton" 1 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.DitherButton ->
            ModelTree.variant "DitherButton" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.DitherSlider ->
            ModelTree.variant "DitherSlider" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.SizeInput ->
            ModelTree.variant "SizeInput" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.ResizeButton ->
            ModelTree.variant "ResizeButton" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.SaveButton ->
            ModelTree.variant "SaveButton" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.NameInput ->
            ModelTree.variant "NameInput" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.LoadButton ->
            ModelTree.variant "LoadButton" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.PicturesViewport ->
            ModelTree.variant "PicturesViewport" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.SavedButton _ ->
            ModelTree.variant "SavedButton" 1 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.RevertButton _ ->
            ModelTree.variant "RevertButton" 1 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.DeleteButton _ ->
            ModelTree.variant "DeleteButton" 1 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.UsagesViewport ->
            ModelTree.variant "UsagesViewport" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.UsageButton _ ->
            ModelTree.variant "UsageButton" 1 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.SpriteButton _ _ ->
            ModelTree.variant "SpriteButton" 2 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.ColorSlider _ ->
            ModelTree.variant "ColorSlider" 1 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.SpaceButton _ ->
            ModelTree.variant "SpaceButton" 1 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.PickButton ->
            ModelTree.variant "PickButton" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.ZoomOutButton ->
            ModelTree.variant "ZoomOutButton" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.ZoomInButton ->
            ModelTree.variant "ZoomInButton" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.ActualSizeButton ->
            ModelTree.variant "ActualSizeButton" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)

        Paint.Types.FitButton ->
            ModelTree.variant "FitButton" 0 (args_Paint_Types_UiId put value) names_Paint_Types_UiId (choose_Paint_Types_UiId put)


args_Paint_Types_UiId put value i =
    case value of
        Paint.Types.ClearButton ->
            ModelTree.noChild i

        Paint.Types.UndoButton ->
            ModelTree.noChild i

        Paint.Types.RedoButton ->
            ModelTree.noChild i

        Paint.Types.Canvas ->
            ModelTree.noChild i

        Paint.Types.ColorButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Paint.Types.ColorButton new))) a0

        Paint.Types.TransparentButton ->
            ModelTree.noChild i

        Paint.Types.BrushButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Paint.Types.BrushButton new))) a0

        Paint.Types.ToolButton a0 ->
            tree_Paint_Types_Tool (ModelTree.Put (\new -> ModelTree.apply put (Paint.Types.ToolButton new))) a0

        Paint.Types.DitherButton ->
            ModelTree.noChild i

        Paint.Types.DitherSlider ->
            ModelTree.noChild i

        Paint.Types.SizeInput ->
            ModelTree.noChild i

        Paint.Types.ResizeButton ->
            ModelTree.noChild i

        Paint.Types.SaveButton ->
            ModelTree.noChild i

        Paint.Types.NameInput ->
            ModelTree.noChild i

        Paint.Types.LoadButton ->
            ModelTree.noChild i

        Paint.Types.PicturesViewport ->
            ModelTree.noChild i

        Paint.Types.SavedButton a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Paint.Types.SavedButton new))) a0

        Paint.Types.RevertButton a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Paint.Types.RevertButton new))) a0

        Paint.Types.DeleteButton a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Paint.Types.DeleteButton new))) a0

        Paint.Types.UsagesViewport ->
            ModelTree.noChild i

        Paint.Types.UsageButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Paint.Types.UsageButton new))) a0

        Paint.Types.SpriteButton a0 a1 ->
            case i of
                0 ->
                    tree_Sprites_Name (ModelTree.Put (\new -> ModelTree.apply put (Paint.Types.SpriteButton new a1))) a0

                _ ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Paint.Types.SpriteButton a0 new))) a1

        Paint.Types.ColorSlider a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Paint.Types.ColorSlider new))) a0

        Paint.Types.SpaceButton a0 ->
            tree_Paint_Types_Space (ModelTree.Put (\new -> ModelTree.apply put (Paint.Types.SpaceButton new))) a0

        Paint.Types.PickButton ->
            ModelTree.noChild i

        Paint.Types.ZoomOutButton ->
            ModelTree.noChild i

        Paint.Types.ZoomInButton ->
            ModelTree.noChild i

        Paint.Types.ActualSizeButton ->
            ModelTree.noChild i

        Paint.Types.FitButton ->
            ModelTree.noChild i


names_Paint_Types_UiId =
    [ "ClearButton"
    , "UndoButton"
    , "RedoButton"
    , "Canvas"
    , "TransparentButton"
    , "DitherButton"
    , "DitherSlider"
    , "SizeInput"
    , "ResizeButton"
    , "SaveButton"
    , "NameInput"
    , "LoadButton"
    , "PicturesViewport"
    , "UsagesViewport"
    , "PickButton"
    , "ZoomOutButton"
    , "ZoomInButton"
    , "ActualSizeButton"
    , "FitButton"
    ]


choose_Paint_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Paint.Types.ClearButton

        1 ->
            ModelTree.apply put Paint.Types.UndoButton

        2 ->
            ModelTree.apply put Paint.Types.RedoButton

        3 ->
            ModelTree.apply put Paint.Types.Canvas

        4 ->
            ModelTree.apply put Paint.Types.TransparentButton

        5 ->
            ModelTree.apply put Paint.Types.DitherButton

        6 ->
            ModelTree.apply put Paint.Types.DitherSlider

        7 ->
            ModelTree.apply put Paint.Types.SizeInput

        8 ->
            ModelTree.apply put Paint.Types.ResizeButton

        9 ->
            ModelTree.apply put Paint.Types.SaveButton

        10 ->
            ModelTree.apply put Paint.Types.NameInput

        11 ->
            ModelTree.apply put Paint.Types.LoadButton

        12 ->
            ModelTree.apply put Paint.Types.PicturesViewport

        13 ->
            ModelTree.apply put Paint.Types.UsagesViewport

        14 ->
            ModelTree.apply put Paint.Types.PickButton

        15 ->
            ModelTree.apply put Paint.Types.ZoomOutButton

        16 ->
            ModelTree.apply put Paint.Types.ZoomInButton

        17 ->
            ModelTree.apply put Paint.Types.ActualSizeButton

        _ ->
            ModelTree.apply put Paint.Types.FitButton


tree_PictureInfo_Format put value =
    case value of
        PictureInfo.Jpeg ->
            ModelTree.variant "Jpeg" 0 ModelTree.noChild names_PictureInfo_Format (choose_PictureInfo_Format put)

        PictureInfo.Png ->
            ModelTree.variant "Png" 0 ModelTree.noChild names_PictureInfo_Format (choose_PictureInfo_Format put)

        PictureInfo.WebP ->
            ModelTree.variant "WebP" 0 ModelTree.noChild names_PictureInfo_Format (choose_PictureInfo_Format put)


names_PictureInfo_Format =
    [ "Jpeg"
    , "Png"
    , "WebP"
    ]


choose_PictureInfo_Format put i =
    case i of
        0 ->
            ModelTree.apply put PictureInfo.Jpeg

        1 ->
            ModelTree.apply put PictureInfo.Png

        _ ->
            ModelTree.apply put PictureInfo.WebP


tree_PictureInfo_Info put value =
    ModelTree.record [ "format", "width", "height", "title", "description", "author", "copyright", "taken", "camera", "lens", "software", "exposure", "fNumber", "iso", "focalLength", "location" ] (field_PictureInfo_Info put value)


field_PictureInfo_Info put value i =
    case i of
        0 ->
            tree_PictureInfo_Format (ModelTree.Put (\x -> ModelTree.apply put { value | format = x })) value.format

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | width = x })) value.width

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | height = x })) value.height

        3 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        4 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | description = x })) value.description

        5 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | author = x })) value.author

        6 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | copyright = x })) value.copyright

        7 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | taken = x })) value.taken

        8 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | camera = x })) value.camera

        9 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | lens = x })) value.lens

        10 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | software = x })) value.software

        11 ->
            ModelTree.maybe (ModelTree.quantity ModelTree.float) (ModelTree.Put (\x -> ModelTree.apply put { value | exposure = x })) value.exposure

        12 ->
            ModelTree.maybe ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | fNumber = x })) value.fNumber

        13 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | iso = x })) value.iso

        14 ->
            ModelTree.maybe (ModelTree.quantity ModelTree.float) (ModelTree.Put (\x -> ModelTree.apply put { value | focalLength = x })) value.focalLength

        _ ->
            ModelTree.maybe tree_PictureInfo_Location (ModelTree.Put (\x -> ModelTree.apply put { value | location = x })) value.location


tree_PictureInfo_Location put value =
    ModelTree.record [ "lat", "lon", "altitude" ] (field_PictureInfo_Location put value)


field_PictureInfo_Location put value i =
    case i of
        0 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | lat = x })) value.lat

        1 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | lon = x })) value.lon

        _ ->
            ModelTree.maybe (ModelTree.quantity ModelTree.float) (ModelTree.Put (\x -> ModelTree.apply put { value | altitude = x })) value.altitude


tree_PictureZoom_Leaving put value =
    ModelTree.record [ "elapsed", "by" ] (field_PictureZoom_Leaving put value)


field_PictureZoom_Leaving put value i =
    case i of
        0 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | elapsed = x })) value.elapsed

        _ ->
            ModelTree.tuple2 ModelTree.float ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | by = x })) value.by


tree_PictureZoom_Model put value =
    ModelTree.record [ "zoom", "count" ] (field_PictureZoom_Model put value)


field_PictureZoom_Model put value i =
    case i of
        0 ->
            ModelTree.maybe tree_PictureZoom_Zoom (ModelTree.Put (\x -> ModelTree.apply put { value | zoom = x })) value.zoom

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | count = x })) value.count


tree_PictureZoom_Placement put value =
    ModelTree.record [ "zoom", "offset" ] (field_PictureZoom_Placement put value)


field_PictureZoom_Placement put value i =
    case i of
        0 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | zoom = x })) value.zoom

        _ ->
            ModelTree.tuple2 ModelTree.float ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | offset = x })) value.offset


tree_PictureZoom_State put value =
    case value of
        PictureZoom.Fetching _ ->
            ModelTree.variant "Fetching" 1 (args_PictureZoom_State put value) names_PictureZoom_State (choose_PictureZoom_State put)

        PictureZoom.Decoding _ ->
            ModelTree.variant "Decoding" 1 (args_PictureZoom_State put value) names_PictureZoom_State (choose_PictureZoom_State put)

        PictureZoom.Shown _ ->
            ModelTree.variant "Shown" 1 (args_PictureZoom_State put value) names_PictureZoom_State (choose_PictureZoom_State put)

        PictureZoom.Failed ->
            ModelTree.variant "Failed" 0 (args_PictureZoom_State put value) names_PictureZoom_State (choose_PictureZoom_State put)


args_PictureZoom_State put value i =
    case value of
        PictureZoom.Fetching a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (PictureZoom.Fetching new))) a0

        PictureZoom.Decoding a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (PictureZoom.Decoding new))) a0

        PictureZoom.Shown a0 ->
            ModelTree.largeData tree_WebViewer_Picture_Picture (ModelTree.Put (\new -> ModelTree.apply put (PictureZoom.Shown new))) a0

        PictureZoom.Failed ->
            ModelTree.noChild i


names_PictureZoom_State =
    [ "Failed"
    ]


choose_PictureZoom_State put _ =
    ModelTree.apply put PictureZoom.Failed


tree_PictureZoom_Zoom put value =
    ModelTree.record [ "app", "number", "address", "description", "state", "placement", "dragging", "leaving" ] (field_PictureZoom_Zoom put value)


field_PictureZoom_Zoom put value i =
    case i of
        0 ->
            tree_UiId_App (ModelTree.Put (\x -> ModelTree.apply put { value | app = x })) value.app

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | description = x })) value.description

        4 ->
            tree_PictureZoom_State (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state

        5 ->
            ModelTree.maybe tree_PictureZoom_Placement (ModelTree.Put (\x -> ModelTree.apply put { value | placement = x })) value.placement

        6 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | dragging = x })) value.dragging

        _ ->
            ModelTree.maybe tree_PictureZoom_Leaving (ModelTree.Put (\x -> ModelTree.apply put { value | leaving = x })) value.leaving


tree_Reddit_Model put value =
    ModelTree.record [ "cookie", "name", "visit", "back", "pictures", "counter", "revealed", "loginProblem", "oldMessages", "oldLoading", "chatLogin", "chats", "chatLoading", "older" ] (field_Reddit_Model put value)


field_Reddit_Model put value i =
    case i of
        0 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | cookie = x })) value.cookie

        1 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        2 ->
            tree_Reddit_Visit (ModelTree.Put (\x -> ModelTree.apply put { value | visit = x })) value.visit

        3 ->
            ModelTree.list tree_Reddit_Visit (ModelTree.Put (\x -> ModelTree.apply put { value | back = x })) value.back

        4 ->
            ModelTree.seqDict ModelTree.string tree_Reddit_PictureEntry (ModelTree.Put (\x -> ModelTree.apply put { value | pictures = x })) value.pictures

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | counter = x })) value.counter

        6 ->
            ModelTree.seqSet (ModelTree.opaqueTree "Reddit.PostId.PostId") (ModelTree.Put (\x -> ModelTree.apply put { value | revealed = x })) value.revealed

        7 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | loginProblem = x })) value.loginProblem

        8 ->
            ModelTree.seqDict (ModelTree.opaqueTree "Reddit.Messages.MessageId") tree_Reddit_Messages_PrivateMessage (ModelTree.Put (\x -> ModelTree.apply put { value | oldMessages = x })) value.oldMessages

        9 ->
            ModelTree.opaqueTree "Reddit.Loading" (ModelTree.Put (\x -> ModelTree.apply put { value | oldLoading = x })) value.oldLoading

        10 ->
            ModelTree.maybe tree_Reddit_Messages_ChatLogin (ModelTree.Put (\x -> ModelTree.apply put { value | chatLogin = x })) value.chatLogin

        11 ->
            ModelTree.seqDict (ModelTree.opaqueTree "Reddit.Messages.RoomId") tree_Reddit_Messages_Room (ModelTree.Put (\x -> ModelTree.apply put { value | chats = x })) value.chats

        12 ->
            ModelTree.opaqueTree "Reddit.Loading" (ModelTree.Put (\x -> ModelTree.apply put { value | chatLoading = x })) value.chatLoading

        _ ->
            ModelTree.maybe tree_Reddit_OlderMessages (ModelTree.Put (\x -> ModelTree.apply put { value | older = x })) value.older


tree_Reddit_OlderMessages put value =
    ModelTree.record [ "room", "loading" ] (field_Reddit_OlderMessages put value)


field_Reddit_OlderMessages put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Reddit.Messages.RoomId" (ModelTree.Put (\x -> ModelTree.apply put { value | room = x })) value.room

        _ ->
            ModelTree.opaqueTree "Reddit.Loading" (ModelTree.Put (\x -> ModelTree.apply put { value | loading = x })) value.loading


tree_Reddit_PictureEntry put value =
    ModelTree.record [ "number", "state" ] (field_Reddit_PictureEntry put value)


field_Reddit_PictureEntry put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        _ ->
            ModelTree.opaqueTree "Reddit.PictureState" (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state


tree_Reddit_Visit put value =
    ModelTree.record [ "number", "screen", "posts", "comments", "folded", "after", "waiting", "problem" ] (field_Reddit_Visit put value)


field_Reddit_Visit put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        1 ->
            tree_Reddit_Api_Screen (ModelTree.Put (\x -> ModelTree.apply put { value | screen = x })) value.screen

        2 ->
            ModelTree.list tree_Reddit_Api_Post (ModelTree.Put (\x -> ModelTree.apply put { value | posts = x })) value.posts

        3 ->
            ModelTree.list tree_Reddit_Api_CommentRow (ModelTree.Put (\x -> ModelTree.apply put { value | comments = x })) value.comments

        4 ->
            ModelTree.seqSet (ModelTree.opaqueTree "Reddit.CommentId.CommentId") (ModelTree.Put (\x -> ModelTree.apply put { value | folded = x })) value.folded

        5 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | after = x })) value.after

        6 ->
            ModelTree.opaqueTree "Reddit.Waiting" (ModelTree.Put (\x -> ModelTree.apply put { value | waiting = x })) value.waiting

        _ ->
            ModelTree.maybe (ModelTree.opaqueTree "Reddit.Problem") (ModelTree.Put (\x -> ModelTree.apply put { value | problem = x })) value.problem


tree_Reddit_Api_Comment put value =
    ModelTree.record [ "id", "author", "score", "created", "depth", "pinned", "body" ] (field_Reddit_Api_Comment put value)


field_Reddit_Api_Comment put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Reddit.CommentId.CommentId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | author = x })) value.author

        2 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | score = x })) value.score

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | created = x })) value.created

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | depth = x })) value.depth

        5 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | pinned = x })) value.pinned

        _ ->
            ModelTree.list tree_WebViewer_Types_Block (ModelTree.Put (\x -> ModelTree.apply put { value | body = x })) value.body


tree_Reddit_Api_CommentRow put value =
    case value of
        Reddit.Api.CommentRow _ ->
            ModelTree.variant "CommentRow" 1 (args_Reddit_Api_CommentRow put value) [] (ModelTree.unchanged put value)

        Reddit.Api.MoreReplies _ ->
            ModelTree.variant "MoreReplies" 1 (args_Reddit_Api_CommentRow put value) [] (ModelTree.unchanged put value)


args_Reddit_Api_CommentRow put value i =
    case value of
        Reddit.Api.CommentRow a0 ->
            tree_Reddit_Api_Comment (ModelTree.Put (\new -> ModelTree.apply put (Reddit.Api.CommentRow new))) a0

        Reddit.Api.MoreReplies a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "count", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | count = x1 })) value1.count ), ( "parent", \() -> ModelTree.opaqueTree "Reddit.CommentId.CommentId" (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | parent = x1 })) value1.parent ), ( "depth", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | depth = x1 })) value1.depth ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Reddit.Api.MoreReplies new))) a0


tree_Reddit_Api_Listing put value =
    case value of
        Reddit.Api.Home ->
            ModelTree.variant "Home" 0 (args_Reddit_Api_Listing put value) names_Reddit_Api_Listing (choose_Reddit_Api_Listing put)

        Reddit.Api.Popular ->
            ModelTree.variant "Popular" 0 (args_Reddit_Api_Listing put value) names_Reddit_Api_Listing (choose_Reddit_Api_Listing put)

        Reddit.Api.Subreddit _ ->
            ModelTree.variant "Subreddit" 1 (args_Reddit_Api_Listing put value) names_Reddit_Api_Listing (choose_Reddit_Api_Listing put)


args_Reddit_Api_Listing put value i =
    case value of
        Reddit.Api.Home ->
            ModelTree.noChild i

        Reddit.Api.Popular ->
            ModelTree.noChild i

        Reddit.Api.Subreddit a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Reddit.Api.Subreddit new))) a0


names_Reddit_Api_Listing =
    [ "Home"
    , "Popular"
    ]


choose_Reddit_Api_Listing put i =
    case i of
        0 ->
            ModelTree.apply put Reddit.Api.Home

        _ ->
            ModelTree.apply put Reddit.Api.Popular


tree_Reddit_Api_Picture put value =
    ModelTree.record [ "url", "width", "height" ] (field_Reddit_Api_Picture put value)


field_Reddit_Api_Picture put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | url = x })) value.url

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | width = x })) value.width

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | height = x })) value.height


tree_Reddit_Api_Post put value =
    ModelTree.record [ "id", "title", "subreddit", "author", "score", "comments", "created", "permalink", "url", "domain", "flair", "pinned", "hidden", "video", "pictures", "body" ] (field_Reddit_Api_Post put value)


field_Reddit_Api_Post put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Reddit.PostId.PostId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | subreddit = x })) value.subreddit

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | author = x })) value.author

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | score = x })) value.score

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | comments = x })) value.comments

        6 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | created = x })) value.created

        7 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | permalink = x })) value.permalink

        8 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | url = x })) value.url

        9 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | domain = x })) value.domain

        10 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | flair = x })) value.flair

        11 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | pinned = x })) value.pinned

        12 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | hidden = x })) value.hidden

        13 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | video = x })) value.video

        14 ->
            ModelTree.list tree_Reddit_Api_Picture (ModelTree.Put (\x -> ModelTree.apply put { value | pictures = x })) value.pictures

        _ ->
            ModelTree.list tree_WebViewer_Types_Block (ModelTree.Put (\x -> ModelTree.apply put { value | body = x })) value.body


tree_Reddit_Api_Screen put value =
    case value of
        Reddit.Api.ListingScreen _ _ ->
            ModelTree.variant "ListingScreen" 2 (args_Reddit_Api_Screen put value) names_Reddit_Api_Screen (choose_Reddit_Api_Screen put)

        Reddit.Api.ThreadScreen _ ->
            ModelTree.variant "ThreadScreen" 1 (args_Reddit_Api_Screen put value) names_Reddit_Api_Screen (choose_Reddit_Api_Screen put)

        Reddit.Api.ChatsScreen ->
            ModelTree.variant "ChatsScreen" 0 (args_Reddit_Api_Screen put value) names_Reddit_Api_Screen (choose_Reddit_Api_Screen put)

        Reddit.Api.ChatScreen _ ->
            ModelTree.variant "ChatScreen" 1 (args_Reddit_Api_Screen put value) names_Reddit_Api_Screen (choose_Reddit_Api_Screen put)

        Reddit.Api.OldMessagesScreen ->
            ModelTree.variant "OldMessagesScreen" 0 (args_Reddit_Api_Screen put value) names_Reddit_Api_Screen (choose_Reddit_Api_Screen put)

        Reddit.Api.OldMessageScreen _ ->
            ModelTree.variant "OldMessageScreen" 1 (args_Reddit_Api_Screen put value) names_Reddit_Api_Screen (choose_Reddit_Api_Screen put)


args_Reddit_Api_Screen put value i =
    case value of
        Reddit.Api.ListingScreen a0 a1 ->
            case i of
                0 ->
                    tree_Reddit_Api_Listing (ModelTree.Put (\new -> ModelTree.apply put (Reddit.Api.ListingScreen new a1))) a0

                _ ->
                    tree_Reddit_Api_Sort (ModelTree.Put (\new -> ModelTree.apply put (Reddit.Api.ListingScreen a0 new))) a1

        Reddit.Api.ThreadScreen a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Reddit.Api.ThreadScreen new))) a0

        Reddit.Api.ChatsScreen ->
            ModelTree.noChild i

        Reddit.Api.ChatScreen a0 ->
            ModelTree.opaqueTree "Reddit.Messages.RoomId" (ModelTree.Put (\new -> ModelTree.apply put (Reddit.Api.ChatScreen new))) a0

        Reddit.Api.OldMessagesScreen ->
            ModelTree.noChild i

        Reddit.Api.OldMessageScreen a0 ->
            ModelTree.opaqueTree "Reddit.Messages.MessageId" (ModelTree.Put (\new -> ModelTree.apply put (Reddit.Api.OldMessageScreen new))) a0


names_Reddit_Api_Screen =
    [ "ChatsScreen"
    , "OldMessagesScreen"
    ]


choose_Reddit_Api_Screen put i =
    case i of
        0 ->
            ModelTree.apply put Reddit.Api.ChatsScreen

        _ ->
            ModelTree.apply put Reddit.Api.OldMessagesScreen


tree_Reddit_Api_Sort put value =
    case value of
        Reddit.Api.Hot ->
            ModelTree.variant "Hot" 0 ModelTree.noChild names_Reddit_Api_Sort (choose_Reddit_Api_Sort put)

        Reddit.Api.New ->
            ModelTree.variant "New" 0 ModelTree.noChild names_Reddit_Api_Sort (choose_Reddit_Api_Sort put)

        Reddit.Api.Top ->
            ModelTree.variant "Top" 0 ModelTree.noChild names_Reddit_Api_Sort (choose_Reddit_Api_Sort put)


names_Reddit_Api_Sort =
    [ "Hot"
    , "New"
    , "Top"
    ]


choose_Reddit_Api_Sort put i =
    case i of
        0 ->
            ModelTree.apply put Reddit.Api.Hot

        1 ->
            ModelTree.apply put Reddit.Api.New

        _ ->
            ModelTree.apply put Reddit.Api.Top


tree_Reddit_Messages_ChatLogin put value =
    ModelTree.record [ "accessToken", "userId" ] (field_Reddit_Messages_ChatLogin put value)


field_Reddit_Messages_ChatLogin put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | accessToken = x })) value.accessToken

        _ ->
            ModelTree.opaqueTree "Reddit.Messages.UserId" (ModelTree.Put (\x -> ModelTree.apply put { value | userId = x })) value.userId


tree_Reddit_Messages_ChatMessage put value =
    ModelTree.record [ "id", "sender", "sent", "text" ] (field_Reddit_Messages_ChatMessage put value)


field_Reddit_Messages_ChatMessage put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Reddit.Messages.EventId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.opaqueTree "Reddit.Messages.UserId" (ModelTree.Put (\x -> ModelTree.apply put { value | sender = x })) value.sender

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | sent = x })) value.sent

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text


tree_Reddit_Messages_PrivateMessage put value =
    ModelTree.record [ "id", "first", "subject", "from", "to", "created", "body" ] (field_Reddit_Messages_PrivateMessage put value)


field_Reddit_Messages_PrivateMessage put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Reddit.Messages.MessageId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.opaqueTree "Reddit.Messages.MessageId" (ModelTree.Put (\x -> ModelTree.apply put { value | first = x })) value.first

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | subject = x })) value.subject

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | from = x })) value.from

        4 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | to = x })) value.to

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | created = x })) value.created

        _ ->
            ModelTree.list tree_WebViewer_Types_Block (ModelTree.Put (\x -> ModelTree.apply put { value | body = x })) value.body


tree_Reddit_Messages_Room put value =
    ModelTree.record [ "name", "members", "heroes", "messages", "before", "invited" ] (field_Reddit_Messages_Room put value)


field_Reddit_Messages_Room put value i =
    case i of
        0 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        1 ->
            ModelTree.seqDict (ModelTree.opaqueTree "Reddit.Messages.UserId") ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | members = x })) value.members

        2 ->
            ModelTree.list (ModelTree.opaqueTree "Reddit.Messages.UserId") (ModelTree.Put (\x -> ModelTree.apply put { value | heroes = x })) value.heroes

        3 ->
            ModelTree.list tree_Reddit_Messages_ChatMessage (ModelTree.Put (\x -> ModelTree.apply put { value | messages = x })) value.messages

        4 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | before = x })) value.before

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | invited = x })) value.invited


tree_Reddit_Types_UiId put value =
    case value of
        Reddit.Types.CookieInput ->
            ModelTree.variant "CookieInput" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.LoginButton ->
            ModelTree.variant "LoginButton" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.LogoutButton ->
            ModelTree.variant "LogoutButton" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.SubredditInput ->
            ModelTree.variant "SubredditInput" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.GoButton ->
            ModelTree.variant "GoButton" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.BackButton ->
            ModelTree.variant "BackButton" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.HomeButton ->
            ModelTree.variant "HomeButton" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.PopularButton ->
            ModelTree.variant "PopularButton" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.RefreshButton ->
            ModelTree.variant "RefreshButton" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.HotButton ->
            ModelTree.variant "HotButton" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.NewButton ->
            ModelTree.variant "NewButton" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.TopButton ->
            ModelTree.variant "TopButton" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.MoreButton ->
            ModelTree.variant "MoreButton" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.AllowAdultsButton ->
            ModelTree.variant "AllowAdultsButton" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.MessagesButton ->
            ModelTree.variant "MessagesButton" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.ChatsButton ->
            ModelTree.variant "ChatsButton" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.OldMessagesButton ->
            ModelTree.variant "OldMessagesButton" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.ConversationButton _ ->
            ModelTree.variant "ConversationButton" 1 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.OlderButton ->
            ModelTree.variant "OlderButton" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.PostsViewport _ ->
            ModelTree.variant "PostsViewport" 1 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.TitleButton _ ->
            ModelTree.variant "TitleButton" 1 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.CommentsButton _ ->
            ModelTree.variant "CommentsButton" 1 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.SubredditButton _ ->
            ModelTree.variant "SubredditButton" 1 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.RevealButton _ ->
            ModelTree.variant "RevealButton" 1 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.CommentButton _ ->
            ModelTree.variant "CommentButton" 1 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.RepliesButton _ ->
            ModelTree.variant "RepliesButton" 1 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)

        Reddit.Types.PostLink ->
            ModelTree.variant "PostLink" 0 (args_Reddit_Types_UiId put value) names_Reddit_Types_UiId (choose_Reddit_Types_UiId put)


args_Reddit_Types_UiId put value i =
    case value of
        Reddit.Types.CookieInput ->
            ModelTree.noChild i

        Reddit.Types.LoginButton ->
            ModelTree.noChild i

        Reddit.Types.LogoutButton ->
            ModelTree.noChild i

        Reddit.Types.SubredditInput ->
            ModelTree.noChild i

        Reddit.Types.GoButton ->
            ModelTree.noChild i

        Reddit.Types.BackButton ->
            ModelTree.noChild i

        Reddit.Types.HomeButton ->
            ModelTree.noChild i

        Reddit.Types.PopularButton ->
            ModelTree.noChild i

        Reddit.Types.RefreshButton ->
            ModelTree.noChild i

        Reddit.Types.HotButton ->
            ModelTree.noChild i

        Reddit.Types.NewButton ->
            ModelTree.noChild i

        Reddit.Types.TopButton ->
            ModelTree.noChild i

        Reddit.Types.MoreButton ->
            ModelTree.noChild i

        Reddit.Types.AllowAdultsButton ->
            ModelTree.noChild i

        Reddit.Types.MessagesButton ->
            ModelTree.noChild i

        Reddit.Types.ChatsButton ->
            ModelTree.noChild i

        Reddit.Types.OldMessagesButton ->
            ModelTree.noChild i

        Reddit.Types.ConversationButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Reddit.Types.ConversationButton new))) a0

        Reddit.Types.OlderButton ->
            ModelTree.noChild i

        Reddit.Types.PostsViewport a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Reddit.Types.PostsViewport new))) a0

        Reddit.Types.TitleButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Reddit.Types.TitleButton new))) a0

        Reddit.Types.CommentsButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Reddit.Types.CommentsButton new))) a0

        Reddit.Types.SubredditButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Reddit.Types.SubredditButton new))) a0

        Reddit.Types.RevealButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Reddit.Types.RevealButton new))) a0

        Reddit.Types.CommentButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Reddit.Types.CommentButton new))) a0

        Reddit.Types.RepliesButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Reddit.Types.RepliesButton new))) a0

        Reddit.Types.PostLink ->
            ModelTree.noChild i


names_Reddit_Types_UiId =
    [ "CookieInput"
    , "LoginButton"
    , "LogoutButton"
    , "SubredditInput"
    , "GoButton"
    , "BackButton"
    , "HomeButton"
    , "PopularButton"
    , "RefreshButton"
    , "HotButton"
    , "NewButton"
    , "TopButton"
    , "MoreButton"
    , "AllowAdultsButton"
    , "MessagesButton"
    , "ChatsButton"
    , "OldMessagesButton"
    , "OlderButton"
    , "PostLink"
    ]


choose_Reddit_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Reddit.Types.CookieInput

        1 ->
            ModelTree.apply put Reddit.Types.LoginButton

        2 ->
            ModelTree.apply put Reddit.Types.LogoutButton

        3 ->
            ModelTree.apply put Reddit.Types.SubredditInput

        4 ->
            ModelTree.apply put Reddit.Types.GoButton

        5 ->
            ModelTree.apply put Reddit.Types.BackButton

        6 ->
            ModelTree.apply put Reddit.Types.HomeButton

        7 ->
            ModelTree.apply put Reddit.Types.PopularButton

        8 ->
            ModelTree.apply put Reddit.Types.RefreshButton

        9 ->
            ModelTree.apply put Reddit.Types.HotButton

        10 ->
            ModelTree.apply put Reddit.Types.NewButton

        11 ->
            ModelTree.apply put Reddit.Types.TopButton

        12 ->
            ModelTree.apply put Reddit.Types.MoreButton

        13 ->
            ModelTree.apply put Reddit.Types.AllowAdultsButton

        14 ->
            ModelTree.apply put Reddit.Types.MessagesButton

        15 ->
            ModelTree.apply put Reddit.Types.ChatsButton

        16 ->
            ModelTree.apply put Reddit.Types.OldMessagesButton

        17 ->
            ModelTree.apply put Reddit.Types.OlderButton

        _ ->
            ModelTree.apply put Reddit.Types.PostLink


tree_Replay_LogPage put value =
    ModelTree.record [ "reader", "newer", "start" ] (field_Replay_LogPage put value)


field_Replay_LogPage put value i =
    case i of
        0 ->
            tree_AuditLog_Reader (ModelTree.Put (\x -> ModelTree.apply put { value | reader = x })) value.reader

        1 ->
            ModelTree.list (ModelTree.maybe (ModelTree.opaqueTree "AuditLog.EntryId")) (ModelTree.Put (\x -> ModelTree.apply put { value | newer = x })) value.newer

        _ ->
            ModelTree.maybe (ModelTree.opaqueTree "AuditLog.EntryId") (ModelTree.Put (\x -> ModelTree.apply put { value | start = x })) value.start


tree_Replay_Model put value =
    ModelTree.record [ "isShown", "selected", "start", "places", "wanted", "showRoutine", "showList", "picked", "hovered", "expanded", "stepper", "log" ] (field_Replay_Model put value)


field_Replay_Model put value i =
    case i of
        0 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | isShown = x })) value.isShown

        1 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | selected = x })) value.selected

        2 ->
            tree_Replay_Types_Start (ModelTree.Put (\x -> ModelTree.apply put { value | start = x })) value.start

        3 ->
            ModelTree.list tree_Replay_Types_Place (ModelTree.Put (\x -> ModelTree.apply put { value | places = x })) value.places

        4 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | wanted = x })) value.wanted

        5 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | showRoutine = x })) value.showRoutine

        6 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | showList = x })) value.showList

        7 ->
            ModelTree.maybe tree_Replay_Types_Spot (ModelTree.Put (\x -> ModelTree.apply put { value | picked = x })) value.picked

        8 ->
            ModelTree.maybe tree_Replay_Types_Spot (ModelTree.Put (\x -> ModelTree.apply put { value | hovered = x })) value.hovered

        9 ->
            ModelTree.set (ModelTree.list ModelTree.int) (ModelTree.Put (\x -> ModelTree.apply put { value | expanded = x })) value.expanded

        10 ->
            ModelTree.opaqueTree "Replay.Stepper.Stepper (not saved)" (ModelTree.Put (\x -> ModelTree.apply put { value | stepper = x })) value.stepper

        _ ->
            ModelTree.maybe tree_Replay_LogPage (ModelTree.Put (\x -> ModelTree.apply put { value | log = x })) value.log


tree_Replay_Types_Key put value =
    ModelTree.tuple2 (ModelTree.tuple2 ModelTree.int ModelTree.int) (ModelTree.tuple2 ModelTree.int ModelTree.int) put value


tree_Replay_Types_Place put value =
    case value of
        Replay.Types.CallAt _ ->
            ModelTree.variant "CallAt" 1 (args_Replay_Types_Place put value) [] (ModelTree.unchanged put value)

        Replay.Types.InnerCall _ _ ->
            ModelTree.variant "InnerCall" 2 (args_Replay_Types_Place put value) [] (ModelTree.unchanged put value)


args_Replay_Types_Place put value i =
    case value of
        Replay.Types.CallAt a0 ->
            tree_Replay_Types_Key (ModelTree.Put (\new -> ModelTree.apply put (Replay.Types.CallAt new))) a0

        Replay.Types.InnerCall a0 a1 ->
            case i of
                0 ->
                    tree_Replay_Types_Key (ModelTree.Put (\new -> ModelTree.apply put (Replay.Types.InnerCall new a1))) a0

                _ ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Replay.Types.InnerCall a0 new))) a1


tree_Replay_Types_Root put value =
    case value of
        Replay.Types.UpdateRoot ->
            ModelTree.variant "UpdateRoot" 0 (args_Replay_Types_Root put value) names_Replay_Types_Root (choose_Replay_Types_Root put)

        Replay.Types.DrawRoot _ ->
            ModelTree.variant "DrawRoot" 1 (args_Replay_Types_Root put value) names_Replay_Types_Root (choose_Replay_Types_Root put)


args_Replay_Types_Root put value i =
    case value of
        Replay.Types.UpdateRoot ->
            ModelTree.noChild i

        Replay.Types.DrawRoot a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Replay.Types.DrawRoot new))) a0


names_Replay_Types_Root =
    [ "UpdateRoot"
    ]


choose_Replay_Types_Root put _ =
    ModelTree.apply put Replay.Types.UpdateRoot


tree_Replay_Types_Spot put value =
    case value of
        Replay.Types.ValueAt _ ->
            ModelTree.variant "ValueAt" 1 (args_Replay_Types_Spot put value) [] (ModelTree.unchanged put value)

        Replay.Types.FunctionAt _ _ ->
            ModelTree.variant "FunctionAt" 2 (args_Replay_Types_Spot put value) [] (ModelTree.unchanged put value)


args_Replay_Types_Spot put value i =
    case value of
        Replay.Types.ValueAt a0 ->
            tree_Replay_Types_Key (ModelTree.Put (\new -> ModelTree.apply put (Replay.Types.ValueAt new))) a0

        Replay.Types.FunctionAt a0 a1 ->
            case i of
                0 ->
                    tree_Replay_Types_Key (ModelTree.Put (\new -> ModelTree.apply put (Replay.Types.FunctionAt new a1))) a0

                _ ->
                    tree_Replay_Types_Key (ModelTree.Put (\new -> ModelTree.apply put (Replay.Types.FunctionAt a0 new))) a1


tree_Replay_Types_Start put value =
    case value of
        Replay.Types.AtRoot _ ->
            ModelTree.variant "AtRoot" 1 (args_Replay_Types_Start put value) [] (ModelTree.unchanged put value)

        Replay.Types.AtFoundCall _ ->
            ModelTree.variant "AtFoundCall" 1 (args_Replay_Types_Start put value) [] (ModelTree.unchanged put value)


args_Replay_Types_Start put value i =
    case value of
        Replay.Types.AtRoot a0 ->
            tree_Replay_Types_Root (ModelTree.Put (\new -> ModelTree.apply put (Replay.Types.AtRoot new))) a0

        Replay.Types.AtFoundCall a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Replay.Types.AtFoundCall new))) a0


tree_Replay_Types_UiId put value =
    case value of
        Replay.Types.ModulesTab ->
            ModelTree.variant "ModulesTab" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.MsgsTab ->
            ModelTree.variant "MsgsTab" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.MsgsViewport ->
            ModelTree.variant "MsgsViewport" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.MsgButton _ ->
            ModelTree.variant "MsgButton" 1 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.ShowRoutineCheckbox ->
            ModelTree.variant "ShowRoutineCheckbox" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.RecentTab ->
            ModelTree.variant "RecentTab" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.LogTab ->
            ModelTree.variant "LogTab" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.LogSearchInput ->
            ModelTree.variant "LogSearchInput" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.LogNewestButton ->
            ModelTree.variant "LogNewestButton" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.LogNewerButton ->
            ModelTree.variant "LogNewerButton" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.LogOlderButton ->
            ModelTree.variant "LogOlderButton" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.LogCopyButton ->
            ModelTree.variant "LogCopyButton" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.LogViewport ->
            ModelTree.variant "LogViewport" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.RecordButton ->
            ModelTree.variant "RecordButton" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.BackToEditingButton ->
            ModelTree.variant "BackToEditingButton" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.EditFunctionButton ->
            ModelTree.variant "EditFunctionButton" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.StartButton _ ->
            ModelTree.variant "StartButton" 1 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.FoundCallsButton ->
            ModelTree.variant "FoundCallsButton" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.FoundCallsViewport ->
            ModelTree.variant "FoundCallsViewport" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.FoundCallButton _ _ ->
            ModelTree.variant "FoundCallButton" 2 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.LevelButton _ ->
            ModelTree.variant "LevelButton" 1 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.CodeViewport ->
            ModelTree.variant "CodeViewport" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.StackViewport ->
            ModelTree.variant "StackViewport" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.SpotButton _ ->
            ModelTree.variant "SpotButton" 1 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.PlaceButton _ ->
            ModelTree.variant "PlaceButton" 1 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.ValuesViewport ->
            ModelTree.variant "ValuesViewport" 0 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)

        Replay.Types.ValueButton _ ->
            ModelTree.variant "ValueButton" 1 (args_Replay_Types_UiId put value) names_Replay_Types_UiId (choose_Replay_Types_UiId put)


args_Replay_Types_UiId put value i =
    case value of
        Replay.Types.ModulesTab ->
            ModelTree.noChild i

        Replay.Types.MsgsTab ->
            ModelTree.noChild i

        Replay.Types.MsgsViewport ->
            ModelTree.noChild i

        Replay.Types.MsgButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Replay.Types.MsgButton new))) a0

        Replay.Types.ShowRoutineCheckbox ->
            ModelTree.noChild i

        Replay.Types.RecentTab ->
            ModelTree.noChild i

        Replay.Types.LogTab ->
            ModelTree.noChild i

        Replay.Types.LogSearchInput ->
            ModelTree.noChild i

        Replay.Types.LogNewestButton ->
            ModelTree.noChild i

        Replay.Types.LogNewerButton ->
            ModelTree.noChild i

        Replay.Types.LogOlderButton ->
            ModelTree.noChild i

        Replay.Types.LogCopyButton ->
            ModelTree.noChild i

        Replay.Types.LogViewport ->
            ModelTree.noChild i

        Replay.Types.RecordButton ->
            ModelTree.noChild i

        Replay.Types.BackToEditingButton ->
            ModelTree.noChild i

        Replay.Types.EditFunctionButton ->
            ModelTree.noChild i

        Replay.Types.StartButton a0 ->
            tree_Replay_Types_Start (ModelTree.Put (\new -> ModelTree.apply put (Replay.Types.StartButton new))) a0

        Replay.Types.FoundCallsButton ->
            ModelTree.noChild i

        Replay.Types.FoundCallsViewport ->
            ModelTree.noChild i

        Replay.Types.FoundCallButton a0 a1 ->
            case i of
                0 ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Replay.Types.FoundCallButton new a1))) a0

                _ ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Replay.Types.FoundCallButton a0 new))) a1

        Replay.Types.LevelButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Replay.Types.LevelButton new))) a0

        Replay.Types.CodeViewport ->
            ModelTree.noChild i

        Replay.Types.StackViewport ->
            ModelTree.noChild i

        Replay.Types.SpotButton a0 ->
            tree_Replay_Types_Spot (ModelTree.Put (\new -> ModelTree.apply put (Replay.Types.SpotButton new))) a0

        Replay.Types.PlaceButton a0 ->
            tree_Replay_Types_Place (ModelTree.Put (\new -> ModelTree.apply put (Replay.Types.PlaceButton new))) a0

        Replay.Types.ValuesViewport ->
            ModelTree.noChild i

        Replay.Types.ValueButton a0 ->
            ModelTree.list ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Replay.Types.ValueButton new))) a0


names_Replay_Types_UiId =
    [ "ModulesTab"
    , "MsgsTab"
    , "MsgsViewport"
    , "ShowRoutineCheckbox"
    , "RecentTab"
    , "LogTab"
    , "LogSearchInput"
    , "LogNewestButton"
    , "LogNewerButton"
    , "LogOlderButton"
    , "LogCopyButton"
    , "LogViewport"
    , "RecordButton"
    , "BackToEditingButton"
    , "EditFunctionButton"
    , "FoundCallsButton"
    , "FoundCallsViewport"
    , "CodeViewport"
    , "StackViewport"
    , "ValuesViewport"
    ]


choose_Replay_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Replay.Types.ModulesTab

        1 ->
            ModelTree.apply put Replay.Types.MsgsTab

        2 ->
            ModelTree.apply put Replay.Types.MsgsViewport

        3 ->
            ModelTree.apply put Replay.Types.ShowRoutineCheckbox

        4 ->
            ModelTree.apply put Replay.Types.RecentTab

        5 ->
            ModelTree.apply put Replay.Types.LogTab

        6 ->
            ModelTree.apply put Replay.Types.LogSearchInput

        7 ->
            ModelTree.apply put Replay.Types.LogNewestButton

        8 ->
            ModelTree.apply put Replay.Types.LogNewerButton

        9 ->
            ModelTree.apply put Replay.Types.LogOlderButton

        10 ->
            ModelTree.apply put Replay.Types.LogCopyButton

        11 ->
            ModelTree.apply put Replay.Types.LogViewport

        12 ->
            ModelTree.apply put Replay.Types.RecordButton

        13 ->
            ModelTree.apply put Replay.Types.BackToEditingButton

        14 ->
            ModelTree.apply put Replay.Types.EditFunctionButton

        15 ->
            ModelTree.apply put Replay.Types.FoundCallsButton

        16 ->
            ModelTree.apply put Replay.Types.FoundCallsViewport

        17 ->
            ModelTree.apply put Replay.Types.CodeViewport

        18 ->
            ModelTree.apply put Replay.Types.StackViewport

        _ ->
            ModelTree.apply put Replay.Types.ValuesViewport


tree_Rules_AllConstructors_FromDeclaration put value =
    ModelTree.record [ "constructors", "listed" ] (field_Rules_AllConstructors_FromDeclaration put value)


field_Rules_AllConstructors_FromDeclaration put value i =
    case i of
        0 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | constructors = x })) value.constructors

        _ ->
            ModelTree.maybe tree_Rules_AllConstructors_Listed (ModelTree.Put (\x -> ModelTree.apply put { value | listed = x })) value.listed


tree_Rules_AllConstructors_Listed put value =
    ModelTree.record [ "region", "moduleName", "typeName", "constructors" ] (field_Rules_AllConstructors_Listed put value)


field_Rules_AllConstructors_Listed put value i =
    case i of
        0 ->
            tree_Rules_Ast_Region (ModelTree.Put (\x -> ModelTree.apply put { value | region = x })) value.region

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | moduleName = x })) value.moduleName

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | typeName = x })) value.typeName

        _ ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | constructors = x })) value.constructors


tree_Rules_Ast_Region put value =
    ModelTree.record [ "start", "end" ] (field_Rules_Ast_Region put value)


field_Rules_Ast_Region put value i =
    case i of
        0 ->
            (\put1 value1 -> ModelTree.fields [ ( "row", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | row = x1 })) value1.row ), ( "column", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | column = x1 })) value1.column ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | start = x })) value.start

        _ ->
            (\put1 value1 -> ModelTree.fields [ ( "row", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | row = x1 })) value1.row ), ( "column", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | column = x1 })) value1.column ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | end = x })) value.end


tree_Rules_Config_FromDeclaration put value =
    case value of
        Rules.Config.Halts _ ->
            ModelTree.variant "Halts" 1 (args_Rules_Config_FromDeclaration put value) [] (ModelTree.unchanged put value)

        Rules.Config.OnlyOwnUiIds _ ->
            ModelTree.variant "OnlyOwnUiIds" 1 (args_Rules_Config_FromDeclaration put value) [] (ModelTree.unchanged put value)

        Rules.Config.QualifiedImports _ ->
            ModelTree.variant "QualifiedImports" 1 (args_Rules_Config_FromDeclaration put value) [] (ModelTree.unchanged put value)

        Rules.Config.Local _ ->
            ModelTree.variant "Local" 1 (args_Rules_Config_FromDeclaration put value) [] (ModelTree.unchanged put value)

        Rules.Config.UnusedCode _ ->
            ModelTree.variant "UnusedCode" 1 (args_Rules_Config_FromDeclaration put value) [] (ModelTree.unchanged put value)

        Rules.Config.UnusedExports _ ->
            ModelTree.variant "UnusedExports" 1 (args_Rules_Config_FromDeclaration put value) [] (ModelTree.unchanged put value)

        Rules.Config.ModuleHeaders _ ->
            ModelTree.variant "ModuleHeaders" 1 (args_Rules_Config_FromDeclaration put value) [] (ModelTree.unchanged put value)

        Rules.Config.AllConstructors _ ->
            ModelTree.variant "AllConstructors" 1 (args_Rules_Config_FromDeclaration put value) [] (ModelTree.unchanged put value)


args_Rules_Config_FromDeclaration put value i =
    case value of
        Rules.Config.Halts a0 ->
            tree_Rules_Halts_Collected (ModelTree.Put (\new -> ModelTree.apply put (Rules.Config.Halts new))) a0

        Rules.Config.OnlyOwnUiIds a0 ->
            tree_Rules_OnlyOwnUiIds_Collected (ModelTree.Put (\new -> ModelTree.apply put (Rules.Config.OnlyOwnUiIds new))) a0

        Rules.Config.QualifiedImports a0 ->
            tree_Rules_QualifiedImports_FromDeclaration (ModelTree.Put (\new -> ModelTree.apply put (Rules.Config.QualifiedImports new))) a0

        Rules.Config.Local a0 ->
            ModelTree.list tree_Rules_Local_Problem (ModelTree.Put (\new -> ModelTree.apply put (Rules.Config.Local new))) a0

        Rules.Config.UnusedCode a0 ->
            tree_Rules_UnusedCode_FromDeclaration (ModelTree.Put (\new -> ModelTree.apply put (Rules.Config.UnusedCode new))) a0

        Rules.Config.UnusedExports a0 ->
            tree_Rules_UnusedExports_FromDeclaration (ModelTree.Put (\new -> ModelTree.apply put (Rules.Config.UnusedExports new))) a0

        Rules.Config.ModuleHeaders a0 ->
            tree_Rules_ModuleHeaders_FromDeclaration (ModelTree.Put (\new -> ModelTree.apply put (Rules.Config.ModuleHeaders new))) a0

        Rules.Config.AllConstructors a0 ->
            tree_Rules_AllConstructors_FromDeclaration (ModelTree.Put (\new -> ModelTree.apply put (Rules.Config.AllConstructors new))) a0


tree_Rules_Config_FromHeader put value =
    case value of
        Rules.Config.NoHeader ->
            ModelTree.variant "NoHeader" 0 (args_Rules_Config_FromHeader put value) names_Rules_Config_FromHeader (choose_Rules_Config_FromHeader put)

        Rules.Config.QualifiedImportsHeader _ ->
            ModelTree.variant "QualifiedImportsHeader" 1 (args_Rules_Config_FromHeader put value) names_Rules_Config_FromHeader (choose_Rules_Config_FromHeader put)

        Rules.Config.UnusedCodeHeader _ ->
            ModelTree.variant "UnusedCodeHeader" 1 (args_Rules_Config_FromHeader put value) names_Rules_Config_FromHeader (choose_Rules_Config_FromHeader put)

        Rules.Config.UnusedExportsHeader _ ->
            ModelTree.variant "UnusedExportsHeader" 1 (args_Rules_Config_FromHeader put value) names_Rules_Config_FromHeader (choose_Rules_Config_FromHeader put)

        Rules.Config.ModuleHeadersHeader _ ->
            ModelTree.variant "ModuleHeadersHeader" 1 (args_Rules_Config_FromHeader put value) names_Rules_Config_FromHeader (choose_Rules_Config_FromHeader put)


args_Rules_Config_FromHeader put value i =
    case value of
        Rules.Config.NoHeader ->
            ModelTree.noChild i

        Rules.Config.QualifiedImportsHeader a0 ->
            ModelTree.list tree_Rules_QualifiedImports_FromImport (ModelTree.Put (\new -> ModelTree.apply put (Rules.Config.QualifiedImportsHeader new))) a0

        Rules.Config.UnusedCodeHeader a0 ->
            tree_Rules_UnusedCode_Header (ModelTree.Put (\new -> ModelTree.apply put (Rules.Config.UnusedCodeHeader new))) a0

        Rules.Config.UnusedExportsHeader a0 ->
            tree_Rules_UnusedExports_Header (ModelTree.Put (\new -> ModelTree.apply put (Rules.Config.UnusedExportsHeader new))) a0

        Rules.Config.ModuleHeadersHeader a0 ->
            tree_Rules_ModuleHeaders_Header (ModelTree.Put (\new -> ModelTree.apply put (Rules.Config.ModuleHeadersHeader new))) a0


names_Rules_Config_FromHeader =
    [ "NoHeader"
    ]


choose_Rules_Config_FromHeader put _ =
    ModelTree.apply put Rules.Config.NoHeader


tree_Rules_Halts_Collected put value =
    ModelTree.record [ "functions", "calls", "unfinished", "positive" ] (field_Rules_Halts_Collected put value)


field_Rules_Halts_Collected put value i =
    case i of
        0 ->
            ModelTree.list tree_Rules_Halts_SizeChange_Function (ModelTree.Put (\x -> ModelTree.apply put { value | functions = x })) value.functions

        1 ->
            ModelTree.list tree_Rules_Halts_SizeChange_Call (ModelTree.Put (\x -> ModelTree.apply put { value | calls = x })) value.calls

        2 ->
            ModelTree.maybe tree_Rules_Ast_Region (ModelTree.Put (\x -> ModelTree.apply put { value | unfinished = x })) value.unfinished

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | positive = x })) value.positive


tree_Rules_Halts_SizeChange_Call put value =
    ModelTree.record [ "from", "to", "region", "changes" ] (field_Rules_Halts_SizeChange_Call put value)


field_Rules_Halts_SizeChange_Call put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | from = x })) value.from

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | to = x })) value.to

        2 ->
            tree_Rules_Ast_Region (ModelTree.Put (\x -> ModelTree.apply put { value | region = x })) value.region

        _ ->
            ModelTree.list tree_Rules_Halts_SizeChange_Change (ModelTree.Put (\x -> ModelTree.apply put { value | changes = x })) value.changes


tree_Rules_Halts_SizeChange_Change put value =
    case value of
        Rules.Halts.SizeChange.Same _ _ _ ->
            ModelTree.variant "Same" 3 (args_Rules_Halts_SizeChange_Change put value) [] (ModelTree.unchanged put value)

        Rules.Halts.SizeChange.Smaller _ _ ->
            ModelTree.variant "Smaller" 2 (args_Rules_Halts_SizeChange_Change put value) [] (ModelTree.unchanged put value)


args_Rules_Halts_SizeChange_Change put value i =
    case value of
        Rules.Halts.SizeChange.Same a0 a1 a2 ->
            case i of
                0 ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Rules.Halts.SizeChange.Same new a1 a2))) a0

                1 ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Rules.Halts.SizeChange.Same a0 new a2))) a1

                _ ->
                    ModelTree.list ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Rules.Halts.SizeChange.Same a0 a1 new))) a2

        Rules.Halts.SizeChange.Smaller a0 a1 ->
            case i of
                0 ->
                    tree_Rules_Halts_SizeChange_Kind (ModelTree.Put (\new -> ModelTree.apply put (Rules.Halts.SizeChange.Smaller new a1))) a0

                _ ->
                    (\put1 value1 -> ModelTree.fields [ ( "from", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | from = x1 })) value1.from ), ( "to", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | to = x1 })) value1.to ), ( "strictly", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | strictly = x1 })) value1.strictly ), ( "ifPositive", \() -> ModelTree.list ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | ifPositive = x1 })) value1.ifPositive ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Rules.Halts.SizeChange.Smaller a0 new))) a1


tree_Rules_Halts_SizeChange_Function put value =
    ModelTree.record [ "id", "name", "region", "inside" ] (field_Rules_Halts_SizeChange_Function put value)


field_Rules_Halts_SizeChange_Function put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        2 ->
            tree_Rules_Ast_Region (ModelTree.Put (\x -> ModelTree.apply put { value | region = x })) value.region

        _ ->
            ModelTree.list (\put1 value1 -> ModelTree.fields [ ( "id", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | id = x1 })) value1.id ), ( "arguments", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | arguments = x1 })) value1.arguments ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | inside = x })) value.inside


tree_Rules_Halts_SizeChange_Kind put value =
    case value of
        Rules.Halts.SizeChange.Levels ->
            ModelTree.variant "Levels" 0 ModelTree.noChild names_Rules_Halts_SizeChange_Kind (choose_Rules_Halts_SizeChange_Kind put)

        Rules.Halts.SizeChange.Length ->
            ModelTree.variant "Length" 0 ModelTree.noChild names_Rules_Halts_SizeChange_Kind (choose_Rules_Halts_SizeChange_Kind put)

        Rules.Halts.SizeChange.Number ->
            ModelTree.variant "Number" 0 ModelTree.noChild names_Rules_Halts_SizeChange_Kind (choose_Rules_Halts_SizeChange_Kind put)

        Rules.Halts.SizeChange.Limit ->
            ModelTree.variant "Limit" 0 ModelTree.noChild names_Rules_Halts_SizeChange_Kind (choose_Rules_Halts_SizeChange_Kind put)


names_Rules_Halts_SizeChange_Kind =
    [ "Levels"
    , "Length"
    , "Number"
    , "Limit"
    ]


choose_Rules_Halts_SizeChange_Kind put i =
    case i of
        0 ->
            ModelTree.apply put Rules.Halts.SizeChange.Levels

        1 ->
            ModelTree.apply put Rules.Halts.SizeChange.Length

        2 ->
            ModelTree.apply put Rules.Halts.SizeChange.Number

        _ ->
            ModelTree.apply put Rules.Halts.SizeChange.Limit


tree_Rules_Local_Problem put value =
    ModelTree.record [ "region", "message", "details", "fixable" ] (field_Rules_Local_Problem put value)


field_Rules_Local_Problem put value i =
    case i of
        0 ->
            tree_Rules_Ast_Region (ModelTree.Put (\x -> ModelTree.apply put { value | region = x })) value.region

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | message = x })) value.message

        2 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | details = x })) value.details

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | fixable = x })) value.fixable


tree_Rules_ModuleHeaders_FromDeclaration put value =
    ModelTree.record [ "unannotated", "isCustomType", "shown", "inConstructors" ] (field_Rules_ModuleHeaders_FromDeclaration put value)


field_Rules_ModuleHeaders_FromDeclaration put value i =
    case i of
        0 ->
            ModelTree.maybe tree_Rules_Ast_Region (ModelTree.Put (\x -> ModelTree.apply put { value | unannotated = x })) value.unannotated

        1 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | isCustomType = x })) value.isCustomType

        2 ->
            ModelTree.list (\put1 value1 -> ModelTree.fields [ ( "region", \() -> tree_Rules_Ast_Region (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | region = x1 })) value1.region ), ( "name", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | name = x1 })) value1.name ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | shown = x })) value.shown

        _ ->
            ModelTree.list (\put1 value1 -> ModelTree.fields [ ( "region", \() -> tree_Rules_Ast_Region (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | region = x1 })) value1.region ), ( "name", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | name = x1 })) value1.name ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | inConstructors = x })) value.inConstructors


tree_Rules_ModuleHeaders_Header put value =
    ModelTree.record [ "exposesAll", "exposes", "documented" ] (field_Rules_ModuleHeaders_Header put value)


field_Rules_ModuleHeaders_Header put value i =
    case i of
        0 ->
            ModelTree.maybe tree_Rules_Ast_Region (ModelTree.Put (\x -> ModelTree.apply put { value | exposesAll = x })) value.exposesAll

        1 ->
            ModelTree.list (\put1 value1 -> ModelTree.fields [ ( "region", \() -> tree_Rules_Ast_Region (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | region = x1 })) value1.region ), ( "name", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | name = x1 })) value1.name ), ( "withConstructors", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | withConstructors = x1 })) value1.withConstructors ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | exposes = x })) value.exposes

        _ ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | documented = x })) value.documented


tree_Rules_OnlyOwnUiIds_Collected put value =
    ModelTree.record [ "apps", "uses" ] (field_Rules_OnlyOwnUiIds_Collected put value)


field_Rules_OnlyOwnUiIds_Collected put value i =
    case i of
        0 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | apps = x })) value.apps

        _ ->
            ModelTree.list tree_Rules_OnlyOwnUiIds_Use (ModelTree.Put (\x -> ModelTree.apply put { value | uses = x })) value.uses


tree_Rules_OnlyOwnUiIds_Use put value =
    ModelTree.record [ "moduleName", "name", "isId", "region" ] (field_Rules_OnlyOwnUiIds_Use put value)


field_Rules_OnlyOwnUiIds_Use put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | moduleName = x })) value.moduleName

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        2 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | isId = x })) value.isId

        _ ->
            tree_Rules_Ast_Region (ModelTree.Put (\x -> ModelTree.apply put { value | region = x })) value.region


tree_Rules_Project_Collected tree_header tree_declaration put value =
    ModelTree.record [ "header", "declarations" ] (field_Rules_Project_Collected tree_header tree_declaration put value)


field_Rules_Project_Collected tree_header tree_declaration put value i =
    case i of
        0 ->
            ModelTree.list (ModelTree.maybe tree_header) (ModelTree.Put (\x -> ModelTree.apply put { value | header = x })) value.header

        _ ->
            ModelTree.list (\put1 value1 -> ModelTree.fields [ ( "name", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | name = x1 })) value1.name ), ( "moved", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | moved = x1 })) value1.moved ), ( "found", \() -> ModelTree.list (ModelTree.maybe tree_declaration) (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | found = x1 })) value1.found ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | declarations = x })) value.declarations


tree_Rules_QualifiedImports_FromDeclaration put value =
    ModelTree.record [ "wrong", "types", "constructors" ] (field_Rules_QualifiedImports_FromDeclaration put value)


field_Rules_QualifiedImports_FromDeclaration put value i =
    case i of
        0 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | wrong = x })) value.wrong

        1 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | types = x })) value.types

        _ ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | constructors = x })) value.constructors


tree_Rules_QualifiedImports_FromImport put value =
    ModelTree.record [ "region", "moduleName", "hasAlias", "exposes", "exposesOperator" ] (field_Rules_QualifiedImports_FromImport put value)


field_Rules_QualifiedImports_FromImport put value i =
    case i of
        0 ->
            tree_Rules_Ast_Region (ModelTree.Put (\x -> ModelTree.apply put { value | region = x })) value.region

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | moduleName = x })) value.moduleName

        2 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | hasAlias = x })) value.hasAlias

        3 ->
            ModelTree.maybe (ModelTree.opaqueTree "Rules.QualifiedImports.ExposesOwnType") (ModelTree.Put (\x -> ModelTree.apply put { value | exposes = x })) value.exposes

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | exposesOperator = x })) value.exposesOperator


tree_Rules_Run_Collected put value =
    tree_Rules_Project_Collected tree_Rules_Config_FromHeader tree_Rules_Config_FromDeclaration put value


tree_Rules_UnusedCode_FromDeclaration put value =
    ModelTree.record [ "region", "constructors", "values", "types", "modules", "problems" ] (field_Rules_UnusedCode_FromDeclaration put value)


field_Rules_UnusedCode_FromDeclaration put value i =
    case i of
        0 ->
            ModelTree.maybe tree_Rules_Ast_Region (ModelTree.Put (\x -> ModelTree.apply put { value | region = x })) value.region

        1 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | constructors = x })) value.constructors

        2 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | values = x })) value.values

        3 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | types = x })) value.types

        4 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | modules = x })) value.modules

        _ ->
            ModelTree.list tree_Rules_UnusedCode_Problem (ModelTree.Put (\x -> ModelTree.apply put { value | problems = x })) value.problems


tree_Rules_UnusedCode_Header put value =
    ModelTree.record [ "exposesAll", "exposes", "imports" ] (field_Rules_UnusedCode_Header put value)


field_Rules_UnusedCode_Header put value i =
    case i of
        0 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | exposesAll = x })) value.exposesAll

        1 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | exposes = x })) value.exposes

        _ ->
            ModelTree.list (\put1 value1 -> ModelTree.fields [ ( "region", \() -> tree_Rules_Ast_Region (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | region = x1 })) value1.region ), ( "moduleName", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | moduleName = x1 })) value1.moduleName ), ( "names", \() -> ModelTree.list ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | names = x1 })) value1.names ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | imports = x })) value.imports


tree_Rules_UnusedCode_Problem put value =
    ModelTree.record [ "region", "name", "kind" ] (field_Rules_UnusedCode_Problem put value)


field_Rules_UnusedCode_Problem put value i =
    case i of
        0 ->
            tree_Rules_Ast_Region (ModelTree.Put (\x -> ModelTree.apply put { value | region = x })) value.region

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        _ ->
            ModelTree.opaqueTree "Rules.UnusedCode.Kind" (ModelTree.Put (\x -> ModelTree.apply put { value | kind = x })) value.kind


tree_Rules_UnusedExports_FromDeclaration put value =
    ModelTree.record [ "constructors", "uses", "shown", "isTest" ] (field_Rules_UnusedExports_FromDeclaration put value)


field_Rules_UnusedExports_FromDeclaration put value i =
    case i of
        0 ->
            ModelTree.list (\put1 value1 -> ModelTree.fields [ ( "region", \() -> tree_Rules_Ast_Region (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | region = x1 })) value1.region ), ( "name", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | name = x1 })) value1.name ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | constructors = x })) value.constructors

        1 ->
            ModelTree.list tree_Rules_UnusedExports_Uses (ModelTree.Put (\x -> ModelTree.apply put { value | uses = x })) value.uses

        2 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | shown = x })) value.shown

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | isTest = x })) value.isTest


tree_Rules_UnusedExports_Header put value =
    ModelTree.record [ "exposes", "imports" ] (field_Rules_UnusedExports_Header put value)


field_Rules_UnusedExports_Header put value i =
    case i of
        0 ->
            ModelTree.list (\put1 value1 -> ModelTree.fields [ ( "region", \() -> tree_Rules_Ast_Region (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | region = x1 })) value1.region ), ( "name", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | name = x1 })) value1.name ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | exposes = x })) value.exposes

        _ ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | imports = x })) value.imports


tree_Rules_UnusedExports_Uses put value =
    ModelTree.record [ "moduleName", "values", "others" ] (field_Rules_UnusedExports_Uses put value)


field_Rules_UnusedExports_Uses put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | moduleName = x })) value.moduleName

        1 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | values = x })) value.values

        _ ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | others = x })) value.others


tree_SavedPictures_Model put value =
    ModelTree.record [ "saves", "count" ] (field_SavedPictures_Model put value)


field_SavedPictures_Model put value i =
    case i of
        0 ->
            ModelTree.seqDict ModelTree.string tree_SavedPictures_Save (ModelTree.Put (\x -> ModelTree.apply put { value | saves = x })) value.saves

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | count = x })) value.count


tree_SavedPictures_Save put value =
    ModelTree.record [ "number", "description", "state" ] (field_SavedPictures_Save put value)


field_SavedPictures_Save put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | description = x })) value.description

        _ ->
            tree_SavedPictures_State (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state


tree_SavedPictures_SavedPicture put value =
    ModelTree.record [ "shownAt", "address", "name", "description", "savedAt", "file", "fileSize", "picture", "preview", "info" ] (field_SavedPictures_SavedPicture put value)


field_SavedPictures_SavedPicture put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | shownAt = x })) value.shownAt

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        3 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | description = x })) value.description

        4 ->
            ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | savedAt = x })) value.savedAt

        5 ->
            ModelTree.largeData ModelTree.bytes (ModelTree.Put (\x -> ModelTree.apply put { value | file = x })) value.file

        6 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | fileSize = x })) value.fileSize

        7 ->
            ModelTree.largeData tree_WebViewer_Picture_Picture (ModelTree.Put (\x -> ModelTree.apply put { value | picture = x })) value.picture

        8 ->
            ModelTree.largeData tree_WebViewer_Picture_Picture (ModelTree.Put (\x -> ModelTree.apply put { value | preview = x })) value.preview

        _ ->
            tree_PictureInfo_Info (ModelTree.Put (\x -> ModelTree.apply put { value | info = x })) value.info


tree_SavedPictures_State put value =
    case value of
        SavedPictures.Fetching _ ->
            ModelTree.variant "Fetching" 1 (args_SavedPictures_State put value) names_SavedPictures_State (choose_SavedPictures_State put)

        SavedPictures.Studying _ _ ->
            ModelTree.variant "Studying" 2 (args_SavedPictures_State put value) names_SavedPictures_State (choose_SavedPictures_State put)

        SavedPictures.Saved ->
            ModelTree.variant "Saved" 0 (args_SavedPictures_State put value) names_SavedPictures_State (choose_SavedPictures_State put)

        SavedPictures.Failed ->
            ModelTree.variant "Failed" 0 (args_SavedPictures_State put value) names_SavedPictures_State (choose_SavedPictures_State put)


args_SavedPictures_State put value i =
    case value of
        SavedPictures.Fetching a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (SavedPictures.Fetching new))) a0

        SavedPictures.Studying a0 a1 ->
            case i of
                0 ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (SavedPictures.Studying new a1))) a0

                _ ->
                    ModelTree.largeData ModelTree.bytes (ModelTree.Put (\new -> ModelTree.apply put (SavedPictures.Studying a0 new))) a1

        SavedPictures.Saved ->
            ModelTree.noChild i

        SavedPictures.Failed ->
            ModelTree.noChild i


names_SavedPictures_State =
    [ "Saved"
    , "Failed"
    ]


choose_SavedPictures_State put i =
    case i of
        0 ->
            ModelTree.apply put SavedPictures.Saved

        _ ->
            ModelTree.apply put SavedPictures.Failed


tree_SoundVolume_Model put value =
    ModelTree.record [ "level", "muted", "lastAdjusted", "gainBefore" ] (field_SoundVolume_Model put value)


field_SoundVolume_Model put value i =
    case i of
        0 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | level = x })) value.level

        1 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | muted = x })) value.muted

        2 ->
            ModelTree.maybe ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | lastAdjusted = x })) value.lastAdjusted

        _ ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | gainBefore = x })) value.gainBefore


tree_Spreadsheet_Model put value =
    ModelTree.record [ "cells", "selected", "editing", "undo", "redo", "copied" ] (field_Spreadsheet_Model put value)


field_Spreadsheet_Model put value i =
    case i of
        0 ->
            ModelTree.dict ModelTree.int ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | cells = x })) value.cells

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | selected = x })) value.selected

        2 ->
            ModelTree.maybe (ModelTree.dict ModelTree.int ModelTree.string) (ModelTree.Put (\x -> ModelTree.apply put { value | editing = x })) value.editing

        3 ->
            ModelTree.list (ModelTree.dict ModelTree.int ModelTree.string) (ModelTree.Put (\x -> ModelTree.apply put { value | undo = x })) value.undo

        4 ->
            ModelTree.list (ModelTree.dict ModelTree.int ModelTree.string) (ModelTree.Put (\x -> ModelTree.apply put { value | redo = x })) value.redo

        _ ->
            ModelTree.maybe (\put1 value1 -> ModelTree.fields [ ( "cell", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | cell = x1 })) value1.cell ), ( "text", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | text = x1 })) value1.text ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | copied = x })) value.copied


tree_Spreadsheet_Types_UiId put value =
    case value of
        Spreadsheet.Types.FormulaBar ->
            ModelTree.variant "FormulaBar" 0 (args_Spreadsheet_Types_UiId put value) names_Spreadsheet_Types_UiId (choose_Spreadsheet_Types_UiId put)

        Spreadsheet.Types.Cell _ ->
            ModelTree.variant "Cell" 1 (args_Spreadsheet_Types_UiId put value) names_Spreadsheet_Types_UiId (choose_Spreadsheet_Types_UiId put)

        Spreadsheet.Types.Rows ->
            ModelTree.variant "Rows" 0 (args_Spreadsheet_Types_UiId put value) names_Spreadsheet_Types_UiId (choose_Spreadsheet_Types_UiId put)


args_Spreadsheet_Types_UiId put value i =
    case value of
        Spreadsheet.Types.FormulaBar ->
            ModelTree.noChild i

        Spreadsheet.Types.Cell a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Spreadsheet.Types.Cell new))) a0

        Spreadsheet.Types.Rows ->
            ModelTree.noChild i


names_Spreadsheet_Types_UiId =
    [ "FormulaBar"
    , "Rows"
    ]


choose_Spreadsheet_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Spreadsheet.Types.FormulaBar

        _ ->
            ModelTree.apply put Spreadsheet.Types.Rows


tree_Sprite_Decoration put value =
    case value of
        Sprite.Underline ->
            ModelTree.variant "Underline" 0 ModelTree.noChild names_Sprite_Decoration (choose_Sprite_Decoration put)

        Sprite.Strikethrough ->
            ModelTree.variant "Strikethrough" 0 ModelTree.noChild names_Sprite_Decoration (choose_Sprite_Decoration put)


names_Sprite_Decoration =
    [ "Underline"
    , "Strikethrough"
    ]


choose_Sprite_Decoration put i =
    case i of
        0 ->
            ModelTree.apply put Sprite.Underline

        _ ->
            ModelTree.apply put Sprite.Strikethrough


tree_Sprite_Font put value =
    case value of
        Sprite.Sans _ ->
            ModelTree.variant "Sans" 1 (args_Sprite_Font put value) names_Sprite_Font (choose_Sprite_Font put)

        Sprite.Mono ->
            ModelTree.variant "Mono" 0 (args_Sprite_Font put value) names_Sprite_Font (choose_Sprite_Font put)


args_Sprite_Font put value i =
    case value of
        Sprite.Sans a0 ->
            tree_Sprite_Style (ModelTree.Put (\new -> ModelTree.apply put (Sprite.Sans new))) a0

        Sprite.Mono ->
            ModelTree.noChild i


names_Sprite_Font =
    [ "Mono"
    ]


choose_Sprite_Font put _ =
    ModelTree.apply put Sprite.Mono


tree_Sprite_FontSize put value =
    case value of
        Sprite.Small ->
            ModelTree.variant "Small" 0 ModelTree.noChild names_Sprite_FontSize (choose_Sprite_FontSize put)

        Sprite.Big ->
            ModelTree.variant "Big" 0 ModelTree.noChild names_Sprite_FontSize (choose_Sprite_FontSize put)

        Sprite.VeryBig ->
            ModelTree.variant "VeryBig" 0 ModelTree.noChild names_Sprite_FontSize (choose_Sprite_FontSize put)


names_Sprite_FontSize =
    [ "Small"
    , "Big"
    , "VeryBig"
    ]


choose_Sprite_FontSize put i =
    case i of
        0 ->
            ModelTree.apply put Sprite.Small

        1 ->
            ModelTree.apply put Sprite.Big

        _ ->
            ModelTree.apply put Sprite.VeryBig


tree_Sprite_Sampling put value =
    case value of
        Sprite.Nearest ->
            ModelTree.variant "Nearest" 0 ModelTree.noChild names_Sprite_Sampling (choose_Sprite_Sampling put)

        Sprite.Linear ->
            ModelTree.variant "Linear" 0 ModelTree.noChild names_Sprite_Sampling (choose_Sprite_Sampling put)


names_Sprite_Sampling =
    [ "Nearest"
    , "Linear"
    ]


choose_Sprite_Sampling put i =
    case i of
        0 ->
            ModelTree.apply put Sprite.Nearest

        _ ->
            ModelTree.apply put Sprite.Linear


tree_Sprite_Segment put value =
    ModelTree.record [ "text", "color", "font", "decorations", "link" ] (field_Sprite_Segment put value)


field_Sprite_Segment put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text

        1 ->
            ModelTree.opaqueTree "Color.Color" (ModelTree.Put (\x -> ModelTree.apply put { value | color = x })) value.color

        2 ->
            tree_Sprite_Font (ModelTree.Put (\x -> ModelTree.apply put { value | font = x })) value.font

        3 ->
            ModelTree.list tree_Sprite_Decoration (ModelTree.Put (\x -> ModelTree.apply put { value | decorations = x })) value.decorations

        _ ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | link = x })) value.link


tree_Sprite_Style put value =
    case value of
        Sprite.Regular ->
            ModelTree.variant "Regular" 0 ModelTree.noChild names_Sprite_Style (choose_Sprite_Style put)

        Sprite.Bold ->
            ModelTree.variant "Bold" 0 ModelTree.noChild names_Sprite_Style (choose_Sprite_Style put)

        Sprite.Italic ->
            ModelTree.variant "Italic" 0 ModelTree.noChild names_Sprite_Style (choose_Sprite_Style put)

        Sprite.BoldItalic ->
            ModelTree.variant "BoldItalic" 0 ModelTree.noChild names_Sprite_Style (choose_Sprite_Style put)


names_Sprite_Style =
    [ "Regular"
    , "Bold"
    , "Italic"
    , "BoldItalic"
    ]


choose_Sprite_Style put i =
    case i of
        0 ->
            ModelTree.apply put Sprite.Regular

        1 ->
            ModelTree.apply put Sprite.Bold

        2 ->
            ModelTree.apply put Sprite.Italic

        _ ->
            ModelTree.apply put Sprite.BoldItalic


tree_Sprites_Name put value =
    case value of
        Sprites.CursorArrow ->
            ModelTree.variant "CursorArrow" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)

        Sprites.CursorCrosshair ->
            ModelTree.variant "CursorCrosshair" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)

        Sprites.CursorMove ->
            ModelTree.variant "CursorMove" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)

        Sprites.CursorNotAllowed ->
            ModelTree.variant "CursorNotAllowed" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)

        Sprites.CursorPointer ->
            ModelTree.variant "CursorPointer" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)

        Sprites.CursorResizeEastWest ->
            ModelTree.variant "CursorResizeEastWest" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)

        Sprites.CursorResizeNorthSouth ->
            ModelTree.variant "CursorResizeNorthSouth" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)

        Sprites.CursorResizeNortheastSouthwest ->
            ModelTree.variant "CursorResizeNortheastSouthwest" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)

        Sprites.CursorResizeNorthwestSoutheast ->
            ModelTree.variant "CursorResizeNorthwestSoutheast" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)

        Sprites.CursorText ->
            ModelTree.variant "CursorText" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)

        Sprites.CursorWait ->
            ModelTree.variant "CursorWait" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)

        Sprites.DotGrid ->
            ModelTree.variant "DotGrid" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)

        Sprites.Solid ->
            ModelTree.variant "Solid" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)

        Sprites.IconDrag ->
            ModelTree.variant "IconDrag" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)

        Sprites.IconUndo ->
            ModelTree.variant "IconUndo" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)

        Sprites.IconRedo ->
            ModelTree.variant "IconRedo" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)

        Sprites.IconCopy ->
            ModelTree.variant "IconCopy" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)

        Sprites.IconCut ->
            ModelTree.variant "IconCut" 0 ModelTree.noChild names_Sprites_Name (choose_Sprites_Name put)


names_Sprites_Name =
    [ "CursorArrow"
    , "CursorCrosshair"
    , "CursorMove"
    , "CursorNotAllowed"
    , "CursorPointer"
    , "CursorResizeEastWest"
    , "CursorResizeNorthSouth"
    , "CursorResizeNortheastSouthwest"
    , "CursorResizeNorthwestSoutheast"
    , "CursorText"
    , "CursorWait"
    , "DotGrid"
    , "Solid"
    , "IconDrag"
    , "IconUndo"
    , "IconRedo"
    , "IconCopy"
    , "IconCut"
    ]


choose_Sprites_Name put i =
    case i of
        0 ->
            ModelTree.apply put Sprites.CursorArrow

        1 ->
            ModelTree.apply put Sprites.CursorCrosshair

        2 ->
            ModelTree.apply put Sprites.CursorMove

        3 ->
            ModelTree.apply put Sprites.CursorNotAllowed

        4 ->
            ModelTree.apply put Sprites.CursorPointer

        5 ->
            ModelTree.apply put Sprites.CursorResizeEastWest

        6 ->
            ModelTree.apply put Sprites.CursorResizeNorthSouth

        7 ->
            ModelTree.apply put Sprites.CursorResizeNortheastSouthwest

        8 ->
            ModelTree.apply put Sprites.CursorResizeNorthwestSoutheast

        9 ->
            ModelTree.apply put Sprites.CursorText

        10 ->
            ModelTree.apply put Sprites.CursorWait

        11 ->
            ModelTree.apply put Sprites.DotGrid

        12 ->
            ModelTree.apply put Sprites.Solid

        13 ->
            ModelTree.apply put Sprites.IconDrag

        14 ->
            ModelTree.apply put Sprites.IconUndo

        15 ->
            ModelTree.apply put Sprites.IconRedo

        16 ->
            ModelTree.apply put Sprites.IconCopy

        _ ->
            ModelTree.apply put Sprites.IconCut


tree_StartupSound_Model put value =
    case value of
        StartupSound.Silent ->
            ModelTree.variant "Silent" 0 (args_StartupSound_Model put value) names_StartupSound_Model (choose_StartupSound_Model put)

        StartupSound.WaitingForTime ->
            ModelTree.variant "WaitingForTime" 0 (args_StartupSound_Model put value) names_StartupSound_Model (choose_StartupSound_Model put)

        StartupSound.PlayingSince _ ->
            ModelTree.variant "PlayingSince" 1 (args_StartupSound_Model put value) names_StartupSound_Model (choose_StartupSound_Model put)


args_StartupSound_Model put value i =
    case value of
        StartupSound.Silent ->
            ModelTree.noChild i

        StartupSound.WaitingForTime ->
            ModelTree.noChild i

        StartupSound.PlayingSince a0 ->
            ModelTree.posix (ModelTree.Put (\new -> ModelTree.apply put (StartupSound.PlayingSince new))) a0


names_StartupSound_Model =
    [ "Silent"
    , "WaitingForTime"
    ]


choose_StartupSound_Model put i =
    case i of
        0 ->
            ModelTree.apply put StartupSound.Silent

        _ ->
            ModelTree.apply put StartupSound.WaitingForTime


tree_Syncthing_Address put value =
    ModelTree.record [ "host", "portNumber" ] (field_Syncthing_Address put value)


field_Syncthing_Address put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | host = x })) value.host

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | portNumber = x })) value.portNumber


tree_Syncthing_Connection put value =
    ModelTree.record [ "id", "done", "lists", "accepted", "heardAt", "sentAt" ] (field_Syncthing_Connection put value)


field_Syncthing_Connection put value i =
    case i of
        0 ->
            tree_Effect_TlsId (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | done = x })) value.done

        2 ->
            ModelTree.list (\put1 value1 -> ModelTree.fields [ ( "number", \() -> tree_Syncthing_ListNumber (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | number = x1 })) value1.number ), ( "isWhole", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | isWhole = x1 })) value1.isWhole ), ( "body", \() -> ModelTree.largeData ModelTree.bytes (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | body = x1 })) value1.body ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | lists = x })) value.lists

        3 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | accepted = x })) value.accepted

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | heardAt = x })) value.heardAt

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | sentAt = x })) value.sentAt


tree_Syncthing_Device put value =
    ModelTree.record [ "name", "address", "link", "retryAt", "problem", "known", "offers" ] (field_Syncthing_Device put value)


field_Syncthing_Device put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        1 ->
            tree_Syncthing_Address (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address

        2 ->
            tree_Syncthing_Link (ModelTree.Put (\x -> ModelTree.apply put { value | link = x })) value.link

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | retryAt = x })) value.retryAt

        4 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | problem = x })) value.problem

        5 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | known = x })) value.known

        _ ->
            ModelTree.seqDict (ModelTree.opaqueTree "Syncthing.FolderId.FolderId") ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | offers = x })) value.offers


tree_Syncthing_Download put value =
    ModelTree.record [ "folder", "path", "device", "version", "size", "blocks", "asked", "pending", "parts" ] (field_Syncthing_Download put value)


field_Syncthing_Download put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Syncthing.FolderId.FolderId" (ModelTree.Put (\x -> ModelTree.apply put { value | folder = x })) value.folder

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | path = x })) value.path

        2 ->
            ModelTree.opaqueTree "Syncthing.DeviceId.DeviceId" (ModelTree.Put (\x -> ModelTree.apply put { value | device = x })) value.device

        3 ->
            tree_Syncthing_Protocol_Version (ModelTree.Put (\x -> ModelTree.apply put { value | version = x })) value.version

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | size = x })) value.size

        5 ->
            tree_Syncthing_Protocol_Blocks (ModelTree.Put (\x -> ModelTree.apply put { value | blocks = x })) value.blocks

        6 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | asked = x })) value.asked

        7 ->
            ModelTree.seqDict tree_Syncthing_Protocol_RequestId (\put1 value1 -> ModelTree.fields [ ( "index", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | index = x1 })) value1.index ), ( "size", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | size = x1 })) value1.size ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | pending = x })) value.pending

        _ ->
            ModelTree.seqDict ModelTree.int ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | parts = x })) value.parts


tree_Syncthing_Entry put value =
    ModelTree.record [ "version", "modified", "size", "blocks", "sources", "state" ] (field_Syncthing_Entry put value)


field_Syncthing_Entry put value i =
    case i of
        0 ->
            tree_Syncthing_Protocol_Version (ModelTree.Put (\x -> ModelTree.apply put { value | version = x })) value.version

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | modified = x })) value.modified

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | size = x })) value.size

        3 ->
            ModelTree.maybe tree_Syncthing_Protocol_Blocks (ModelTree.Put (\x -> ModelTree.apply put { value | blocks = x })) value.blocks

        4 ->
            ModelTree.list (ModelTree.opaqueTree "Syncthing.DeviceId.DeviceId") (ModelTree.Put (\x -> ModelTree.apply put { value | sources = x })) value.sources

        _ ->
            tree_Syncthing_FileState (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state


tree_Syncthing_File put value =
    ModelTree.record [ "folder", "path", "address", "name" ] (field_Syncthing_File put value)


field_Syncthing_File put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Syncthing.FolderId.FolderId" (ModelTree.Put (\x -> ModelTree.apply put { value | folder = x })) value.folder

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | path = x })) value.path

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name


tree_Syncthing_FileNumber put value =
    case value of
        Syncthing.FileNumber _ ->
            ModelTree.variant "FileNumber" 1 (args_Syncthing_FileNumber put value) [] (ModelTree.unchanged put value)


args_Syncthing_FileNumber put value i =
    case value of
        Syncthing.FileNumber a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.FileNumber new))) a0


tree_Syncthing_FileState put value =
    case value of
        Syncthing.Deleted ->
            ModelTree.variant "Deleted" 0 (args_Syncthing_FileState put value) names_Syncthing_FileState (choose_Syncthing_FileState put)

        Syncthing.Skipped _ ->
            ModelTree.variant "Skipped" 1 (args_Syncthing_FileState put value) names_Syncthing_FileState (choose_Syncthing_FileState put)

        Syncthing.Waiting ->
            ModelTree.variant "Waiting" 0 (args_Syncthing_FileState put value) names_Syncthing_FileState (choose_Syncthing_FileState put)

        Syncthing.Failed _ ->
            ModelTree.variant "Failed" 1 (args_Syncthing_FileState put value) names_Syncthing_FileState (choose_Syncthing_FileState put)

        Syncthing.Synced _ ->
            ModelTree.variant "Synced" 1 (args_Syncthing_FileState put value) names_Syncthing_FileState (choose_Syncthing_FileState put)

        Syncthing.Removed ->
            ModelTree.variant "Removed" 0 (args_Syncthing_FileState put value) names_Syncthing_FileState (choose_Syncthing_FileState put)


args_Syncthing_FileState put value i =
    case value of
        Syncthing.Deleted ->
            ModelTree.noChild i

        Syncthing.Skipped a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.Skipped new))) a0

        Syncthing.Waiting ->
            ModelTree.noChild i

        Syncthing.Failed a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.Failed new))) a0

        Syncthing.Synced a0 ->
            ModelTree.maybe (ModelTree.largeData ModelTree.bytes) (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.Synced new))) a0

        Syncthing.Removed ->
            ModelTree.noChild i


names_Syncthing_FileState =
    [ "Deleted"
    , "Waiting"
    , "Removed"
    ]


choose_Syncthing_FileState put i =
    case i of
        0 ->
            ModelTree.apply put Syncthing.Deleted

        1 ->
            ModelTree.apply put Syncthing.Waiting

        _ ->
            ModelTree.apply put Syncthing.Removed


tree_Syncthing_Files put value =
    ModelTree.record [ "waiting", "failed", "skipped", "texts", "given", "removed", "deleted" ] (field_Syncthing_Files put value)


field_Syncthing_Files put value i =
    case i of
        0 ->
            ModelTree.seqDict ModelTree.string tree_Syncthing_Entry (ModelTree.Put (\x -> ModelTree.apply put { value | waiting = x })) value.waiting

        1 ->
            ModelTree.seqDict ModelTree.string tree_Syncthing_Entry (ModelTree.Put (\x -> ModelTree.apply put { value | failed = x })) value.failed

        2 ->
            ModelTree.seqDict ModelTree.string tree_Syncthing_Entry (ModelTree.Put (\x -> ModelTree.apply put { value | skipped = x })) value.skipped

        3 ->
            ModelTree.seqDict ModelTree.string tree_Syncthing_Entry (ModelTree.Put (\x -> ModelTree.apply put { value | texts = x })) value.texts

        4 ->
            ModelTree.seqDict ModelTree.string tree_Syncthing_Entry (ModelTree.Put (\x -> ModelTree.apply put { value | given = x })) value.given

        5 ->
            ModelTree.seqDict ModelTree.string tree_Syncthing_Entry (ModelTree.Put (\x -> ModelTree.apply put { value | removed = x })) value.removed

        _ ->
            ModelTree.seqDict ModelTree.string tree_Syncthing_Entry (ModelTree.Put (\x -> ModelTree.apply put { value | deleted = x })) value.deleted


tree_Syncthing_Folder put value =
    ModelTree.record [ "label", "isPaused", "files", "progress" ] (field_Syncthing_Folder put value)


field_Syncthing_Folder put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | label = x })) value.label

        1 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | isPaused = x })) value.isPaused

        2 ->
            tree_Syncthing_Files (ModelTree.Put (\x -> ModelTree.apply put { value | files = x })) value.files

        _ ->
            ModelTree.seqDict (ModelTree.opaqueTree "Syncthing.DeviceId.DeviceId") (\put1 value1 -> ModelTree.fields [ ( "indexId", \() -> tree_Syncthing_Protobuf_Long (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | indexId = x1 })) value1.indexId ), ( "sequence", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | sequence = x1 })) value1.sequence ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | progress = x })) value.progress


tree_Syncthing_Identity put value =
    ModelTree.record [ "certificate", "key", "id" ] (field_Syncthing_Identity put value)


field_Syncthing_Identity put value i =
    case i of
        0 ->
            ModelTree.bytes (ModelTree.Put (\x -> ModelTree.apply put { value | certificate = x })) value.certificate

        1 ->
            ModelTree.bytes (ModelTree.Put (\x -> ModelTree.apply put { value | key = x })) value.key

        _ ->
            ModelTree.opaqueTree "Syncthing.DeviceId.DeviceId" (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id


tree_Syncthing_Joining put value =
    ModelTree.record [ "folder", "path", "device", "version" ] (field_Syncthing_Joining put value)


field_Syncthing_Joining put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Syncthing.FolderId.FolderId" (ModelTree.Put (\x -> ModelTree.apply put { value | folder = x })) value.folder

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | path = x })) value.path

        2 ->
            ModelTree.opaqueTree "Syncthing.DeviceId.DeviceId" (ModelTree.Put (\x -> ModelTree.apply put { value | device = x })) value.device

        _ ->
            tree_Syncthing_Protocol_Version (ModelTree.Put (\x -> ModelTree.apply put { value | version = x })) value.version


tree_Syncthing_Link put value =
    case value of
        Syncthing.NotConnected ->
            ModelTree.variant "NotConnected" 0 (args_Syncthing_Link put value) names_Syncthing_Link (choose_Syncthing_Link put)

        Syncthing.Connecting _ ->
            ModelTree.variant "Connecting" 1 (args_Syncthing_Link put value) names_Syncthing_Link (choose_Syncthing_Link put)

        Syncthing.Connected _ ->
            ModelTree.variant "Connected" 1 (args_Syncthing_Link put value) names_Syncthing_Link (choose_Syncthing_Link put)


args_Syncthing_Link put value i =
    case value of
        Syncthing.NotConnected ->
            ModelTree.noChild i

        Syncthing.Connecting a0 ->
            tree_Syncthing_Opening (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.Connecting new))) a0

        Syncthing.Connected a0 ->
            tree_Syncthing_Connection (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.Connected new))) a0


names_Syncthing_Link =
    [ "NotConnected"
    ]


choose_Syncthing_Link put _ =
    ModelTree.apply put Syncthing.NotConnected


tree_Syncthing_ListNumber put value =
    case value of
        Syncthing.ListNumber _ ->
            ModelTree.variant "ListNumber" 1 (args_Syncthing_ListNumber put value) [] (ModelTree.unchanged put value)


args_Syncthing_ListNumber put value i =
    case value of
        Syncthing.ListNumber a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.ListNumber new))) a0


tree_Syncthing_Listed put value =
    ModelTree.record [ "folder", "search", "paths" ] (field_Syncthing_Listed put value)


field_Syncthing_Listed put value i =
    case i of
        0 ->
            ModelTree.opaqueTree "Syncthing.FolderId.FolderId" (ModelTree.Put (\x -> ModelTree.apply put { value | folder = x })) value.folder

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | search = x })) value.search

        _ ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | paths = x })) value.paths


tree_Syncthing_Model put value =
    ModelTree.record [ "identity", "devices", "folders", "nearby", "address", "trying", "download", "joining", "reading", "studying", "next", "count", "tickedAt", "diskLow", "listed", "removing", "error" ] (field_Syncthing_Model put value)


field_Syncthing_Model put value i =
    case i of
        0 ->
            ModelTree.maybe tree_Syncthing_Identity (ModelTree.Put (\x -> ModelTree.apply put { value | identity = x })) value.identity

        1 ->
            ModelTree.seqDict (ModelTree.opaqueTree "Syncthing.DeviceId.DeviceId") tree_Syncthing_Device (ModelTree.Put (\x -> ModelTree.apply put { value | devices = x })) value.devices

        2 ->
            ModelTree.seqDict (ModelTree.opaqueTree "Syncthing.FolderId.FolderId") tree_Syncthing_Folder (ModelTree.Put (\x -> ModelTree.apply put { value | folders = x })) value.folders

        3 ->
            ModelTree.seqDict (ModelTree.opaqueTree "Syncthing.DeviceId.DeviceId") tree_Syncthing_Nearby (ModelTree.Put (\x -> ModelTree.apply put { value | nearby = x })) value.nearby

        4 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address

        5 ->
            ModelTree.maybe tree_Syncthing_Opening (ModelTree.Put (\x -> ModelTree.apply put { value | trying = x })) value.trying

        6 ->
            ModelTree.maybe tree_Syncthing_Download (ModelTree.Put (\x -> ModelTree.apply put { value | download = x })) value.download

        7 ->
            ModelTree.seqDict (ModelTree.opaqueTree "Syncthing.JoinId") tree_Syncthing_Joining (ModelTree.Put (\x -> ModelTree.apply put { value | joining = x })) value.joining

        8 ->
            ModelTree.seqDict tree_Syncthing_FileNumber tree_Syncthing_Joining (ModelTree.Put (\x -> ModelTree.apply put { value | reading = x })) value.reading

        9 ->
            ModelTree.seqDict ModelTree.string tree_Syncthing_File (ModelTree.Put (\x -> ModelTree.apply put { value | studying = x })) value.studying

        10 ->
            ModelTree.list (ModelTree.tuple2 (ModelTree.opaqueTree "Syncthing.FolderId.FolderId") ModelTree.string) (ModelTree.Put (\x -> ModelTree.apply put { value | next = x })) value.next

        11 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | count = x })) value.count

        12 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | tickedAt = x })) value.tickedAt

        13 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | diskLow = x })) value.diskLow

        14 ->
            ModelTree.maybe tree_Syncthing_Listed (ModelTree.Put (\x -> ModelTree.apply put { value | listed = x })) value.listed

        15 ->
            ModelTree.maybe (ModelTree.opaqueTree "Syncthing.FolderId.FolderId") (ModelTree.Put (\x -> ModelTree.apply put { value | removing = x })) value.removing

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | error = x })) value.error


tree_Syncthing_Nearby put value =
    ModelTree.record [ "address", "heardAt" ] (field_Syncthing_Nearby put value)


field_Syncthing_Nearby put value i =
    case i of
        0 ->
            tree_Syncthing_Address (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | heardAt = x })) value.heardAt


tree_Syncthing_Opening put value =
    ModelTree.record [ "connection", "address", "since" ] (field_Syncthing_Opening put value)


field_Syncthing_Opening put value i =
    case i of
        0 ->
            tree_Effect_TlsId (ModelTree.Put (\x -> ModelTree.apply put { value | connection = x })) value.connection

        1 ->
            tree_Syncthing_Address (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | since = x })) value.since


tree_Syncthing_Protobuf_Long put value =
    ModelTree.tuple2 ModelTree.int ModelTree.int put value


tree_Syncthing_Protocol_Blocks put value =
    ModelTree.record [ "blockSize", "hashes", "start" ] (field_Syncthing_Protocol_Blocks put value)


field_Syncthing_Protocol_Blocks put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | blockSize = x })) value.blockSize

        1 ->
            ModelTree.largeData ModelTree.bytes (ModelTree.Put (\x -> ModelTree.apply put { value | hashes = x })) value.hashes

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | start = x })) value.start


tree_Syncthing_Protocol_RequestId put value =
    case value of
        Syncthing.Protocol.RequestId _ ->
            ModelTree.variant "RequestId" 1 (args_Syncthing_Protocol_RequestId put value) [] (ModelTree.unchanged put value)


args_Syncthing_Protocol_RequestId put value i =
    case value of
        Syncthing.Protocol.RequestId a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.Protocol.RequestId new))) a0


tree_Syncthing_Protocol_Version put value =
    ModelTree.list (ModelTree.tuple2 tree_Syncthing_Protobuf_Long ModelTree.int) put value


tree_Syncthing_Types_Kind put value =
    case value of
        Syncthing.Types.Song ->
            ModelTree.variant "Song" 0 ModelTree.noChild names_Syncthing_Types_Kind (choose_Syncthing_Types_Kind put)

        Syncthing.Types.Video ->
            ModelTree.variant "Video" 0 ModelTree.noChild names_Syncthing_Types_Kind (choose_Syncthing_Types_Kind put)

        Syncthing.Types.Picture ->
            ModelTree.variant "Picture" 0 ModelTree.noChild names_Syncthing_Types_Kind (choose_Syncthing_Types_Kind put)

        Syncthing.Types.Game ->
            ModelTree.variant "Game" 0 ModelTree.noChild names_Syncthing_Types_Kind (choose_Syncthing_Types_Kind put)

        Syncthing.Types.Text ->
            ModelTree.variant "Text" 0 ModelTree.noChild names_Syncthing_Types_Kind (choose_Syncthing_Types_Kind put)

        Syncthing.Types.Midi ->
            ModelTree.variant "Midi" 0 ModelTree.noChild names_Syncthing_Types_Kind (choose_Syncthing_Types_Kind put)


names_Syncthing_Types_Kind =
    [ "Song"
    , "Video"
    , "Picture"
    , "Game"
    , "Text"
    , "Midi"
    ]


choose_Syncthing_Types_Kind put i =
    case i of
        0 ->
            ModelTree.apply put Syncthing.Types.Song

        1 ->
            ModelTree.apply put Syncthing.Types.Video

        2 ->
            ModelTree.apply put Syncthing.Types.Picture

        3 ->
            ModelTree.apply put Syncthing.Types.Game

        4 ->
            ModelTree.apply put Syncthing.Types.Text

        _ ->
            ModelTree.apply put Syncthing.Types.Midi


tree_Syncthing_Types_UiId put value =
    case value of
        Syncthing.Types.AddressInput ->
            ModelTree.variant "AddressInput" 0 (args_Syncthing_Types_UiId put value) names_Syncthing_Types_UiId (choose_Syncthing_Types_UiId put)

        Syncthing.Types.ConnectButton ->
            ModelTree.variant "ConnectButton" 0 (args_Syncthing_Types_UiId put value) names_Syncthing_Types_UiId (choose_Syncthing_Types_UiId put)

        Syncthing.Types.NearbyButton _ ->
            ModelTree.variant "NearbyButton" 1 (args_Syncthing_Types_UiId put value) names_Syncthing_Types_UiId (choose_Syncthing_Types_UiId put)

        Syncthing.Types.RemoveDeviceButton _ ->
            ModelTree.variant "RemoveDeviceButton" 1 (args_Syncthing_Types_UiId put value) names_Syncthing_Types_UiId (choose_Syncthing_Types_UiId put)

        Syncthing.Types.SyncButton _ ->
            ModelTree.variant "SyncButton" 1 (args_Syncthing_Types_UiId put value) names_Syncthing_Types_UiId (choose_Syncthing_Types_UiId put)

        Syncthing.Types.PauseButton _ ->
            ModelTree.variant "PauseButton" 1 (args_Syncthing_Types_UiId put value) names_Syncthing_Types_UiId (choose_Syncthing_Types_UiId put)

        Syncthing.Types.RemoveFolderButton _ ->
            ModelTree.variant "RemoveFolderButton" 1 (args_Syncthing_Types_UiId put value) names_Syncthing_Types_UiId (choose_Syncthing_Types_UiId put)

        Syncthing.Types.ConfirmRemoveButton _ ->
            ModelTree.variant "ConfirmRemoveButton" 1 (args_Syncthing_Types_UiId put value) names_Syncthing_Types_UiId (choose_Syncthing_Types_UiId put)

        Syncthing.Types.CancelRemoveButton ->
            ModelTree.variant "CancelRemoveButton" 0 (args_Syncthing_Types_UiId put value) names_Syncthing_Types_UiId (choose_Syncthing_Types_UiId put)

        Syncthing.Types.FilesButton _ ->
            ModelTree.variant "FilesButton" 1 (args_Syncthing_Types_UiId put value) names_Syncthing_Types_UiId (choose_Syncthing_Types_UiId put)

        Syncthing.Types.OpenButton _ _ ->
            ModelTree.variant "OpenButton" 2 (args_Syncthing_Types_UiId put value) names_Syncthing_Types_UiId (choose_Syncthing_Types_UiId put)

        Syncthing.Types.FetchButton _ _ ->
            ModelTree.variant "FetchButton" 2 (args_Syncthing_Types_UiId put value) names_Syncthing_Types_UiId (choose_Syncthing_Types_UiId put)

        Syncthing.Types.SearchInput ->
            ModelTree.variant "SearchInput" 0 (args_Syncthing_Types_UiId put value) names_Syncthing_Types_UiId (choose_Syncthing_Types_UiId put)

        Syncthing.Types.Viewport ->
            ModelTree.variant "Viewport" 0 (args_Syncthing_Types_UiId put value) names_Syncthing_Types_UiId (choose_Syncthing_Types_UiId put)


args_Syncthing_Types_UiId put value i =
    case value of
        Syncthing.Types.AddressInput ->
            ModelTree.noChild i

        Syncthing.Types.ConnectButton ->
            ModelTree.noChild i

        Syncthing.Types.NearbyButton a0 ->
            ModelTree.opaqueTree "Syncthing.DeviceId.DeviceId" (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.Types.NearbyButton new))) a0

        Syncthing.Types.RemoveDeviceButton a0 ->
            ModelTree.opaqueTree "Syncthing.DeviceId.DeviceId" (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.Types.RemoveDeviceButton new))) a0

        Syncthing.Types.SyncButton a0 ->
            ModelTree.opaqueTree "Syncthing.FolderId.FolderId" (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.Types.SyncButton new))) a0

        Syncthing.Types.PauseButton a0 ->
            ModelTree.opaqueTree "Syncthing.FolderId.FolderId" (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.Types.PauseButton new))) a0

        Syncthing.Types.RemoveFolderButton a0 ->
            ModelTree.opaqueTree "Syncthing.FolderId.FolderId" (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.Types.RemoveFolderButton new))) a0

        Syncthing.Types.ConfirmRemoveButton a0 ->
            ModelTree.opaqueTree "Syncthing.FolderId.FolderId" (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.Types.ConfirmRemoveButton new))) a0

        Syncthing.Types.CancelRemoveButton ->
            ModelTree.noChild i

        Syncthing.Types.FilesButton a0 ->
            ModelTree.opaqueTree "Syncthing.FolderId.FolderId" (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.Types.FilesButton new))) a0

        Syncthing.Types.OpenButton a0 a1 ->
            case i of
                0 ->
                    ModelTree.opaqueTree "Syncthing.FolderId.FolderId" (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.Types.OpenButton new a1))) a0

                _ ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.Types.OpenButton a0 new))) a1

        Syncthing.Types.FetchButton a0 a1 ->
            case i of
                0 ->
                    ModelTree.opaqueTree "Syncthing.FolderId.FolderId" (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.Types.FetchButton new a1))) a0

                _ ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Syncthing.Types.FetchButton a0 new))) a1

        Syncthing.Types.SearchInput ->
            ModelTree.noChild i

        Syncthing.Types.Viewport ->
            ModelTree.noChild i


names_Syncthing_Types_UiId =
    [ "AddressInput"
    , "ConnectButton"
    , "CancelRemoveButton"
    , "SearchInput"
    , "Viewport"
    ]


choose_Syncthing_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Syncthing.Types.AddressInput

        1 ->
            ModelTree.apply put Syncthing.Types.ConnectButton

        2 ->
            ModelTree.apply put Syncthing.Types.CancelRemoveButton

        3 ->
            ModelTree.apply put Syncthing.Types.SearchInput

        _ ->
            ModelTree.apply put Syncthing.Types.Viewport


tree_SystemInfo_Model put value =
    ModelTree.record [ "tab", "period", "lastDay", "drag" ] (field_SystemInfo_Model put value)


field_SystemInfo_Model put value i =
    case i of
        0 ->
            tree_SystemInfo_Types_Tab (ModelTree.Put (\x -> ModelTree.apply put { value | tab = x })) value.tab

        1 ->
            tree_SystemInfo_Types_Period (ModelTree.Put (\x -> ModelTree.apply put { value | period = x })) value.period

        2 ->
            ModelTree.maybe tree_ActiveTime_Day (ModelTree.Put (\x -> ModelTree.apply put { value | lastDay = x })) value.lastDay

        _ ->
            ModelTree.maybe (\put1 value1 -> ModelTree.fields [ ( "display", \() -> tree_Display_Connector (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | display = x1 })) value1.display ), ( "by", \() -> tree_Coord_Coord (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | by = x1 })) value1.by ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | drag = x })) value.drag


tree_SystemInfo_Types_FrameTiming put value =
    ModelTree.record [ "interval", "elm", "submit", "received", "queued", "gpu", "shown" ] (field_SystemInfo_Types_FrameTiming put value)


field_SystemInfo_Types_FrameTiming put value i =
    case i of
        0 ->
            ModelTree.maybe ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | interval = x })) value.interval

        1 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | elm = x })) value.elm

        2 ->
            ModelTree.maybe ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | submit = x })) value.submit

        3 ->
            ModelTree.maybe ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | received = x })) value.received

        4 ->
            ModelTree.maybe ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | queued = x })) value.queued

        5 ->
            ModelTree.maybe ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | gpu = x })) value.gpu

        _ ->
            ModelTree.maybe ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | shown = x })) value.shown


tree_SystemInfo_Types_Period put value =
    case value of
        SystemInfo.Types.OneDay ->
            ModelTree.variant "OneDay" 0 ModelTree.noChild names_SystemInfo_Types_Period (choose_SystemInfo_Types_Period put)

        SystemInfo.Types.SevenDays ->
            ModelTree.variant "SevenDays" 0 ModelTree.noChild names_SystemInfo_Types_Period (choose_SystemInfo_Types_Period put)

        SystemInfo.Types.ThirtyDays ->
            ModelTree.variant "ThirtyDays" 0 ModelTree.noChild names_SystemInfo_Types_Period (choose_SystemInfo_Types_Period put)

        SystemInfo.Types.AllTime ->
            ModelTree.variant "AllTime" 0 ModelTree.noChild names_SystemInfo_Types_Period (choose_SystemInfo_Types_Period put)


names_SystemInfo_Types_Period =
    [ "OneDay"
    , "SevenDays"
    , "ThirtyDays"
    , "AllTime"
    ]


choose_SystemInfo_Types_Period put i =
    case i of
        0 ->
            ModelTree.apply put SystemInfo.Types.OneDay

        1 ->
            ModelTree.apply put SystemInfo.Types.SevenDays

        2 ->
            ModelTree.apply put SystemInfo.Types.ThirtyDays

        _ ->
            ModelTree.apply put SystemInfo.Types.AllTime


tree_SystemInfo_Types_RendererInfo put value =
    ModelTree.record [ "gpu", "name", "hardwareCursor" ] (field_SystemInfo_Types_RendererInfo put value)


field_SystemInfo_Types_RendererInfo put value i =
    case i of
        0 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | gpu = x })) value.gpu

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | hardwareCursor = x })) value.hardwareCursor


tree_SystemInfo_Types_SleepReport put value =
    ModelTree.record [ "at", "asleepS", "kind", "lowPowerS", "wokeBy", "alarmS", "alarmError", "error" ] (field_SystemInfo_Types_SleepReport put value)


field_SystemInfo_Types_SleepReport put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | at = x })) value.at

        1 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | asleepS = x })) value.asleepS

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | kind = x })) value.kind

        3 ->
            ModelTree.maybe ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | lowPowerS = x })) value.lowPowerS

        4 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | wokeBy = x })) value.wokeBy

        5 ->
            ModelTree.maybe ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | alarmS = x })) value.alarmS

        6 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | alarmError = x })) value.alarmError

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | error = x })) value.error


tree_SystemInfo_Types_Sleeps put value =
    ModelTree.record [ "reports", "noDriver" ] (field_SystemInfo_Types_Sleeps put value)


field_SystemInfo_Types_Sleeps put value i =
    case i of
        0 ->
            ModelTree.list tree_SystemInfo_Types_SleepReport (ModelTree.Put (\x -> ModelTree.apply put { value | reports = x })) value.reports

        _ ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | noDriver = x })) value.noDriver


tree_SystemInfo_Types_SystemStats put value =
    ModelTree.record [ "cores", "cpu", "cpuElm", "cpuHost", "cpuGpu", "memUsed", "memTotal", "elmMemory", "dataDisk" ] (field_SystemInfo_Types_SystemStats put value)


field_SystemInfo_Types_SystemStats put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | cores = x })) value.cores

        1 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | cpu = x })) value.cpu

        2 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | cpuElm = x })) value.cpuElm

        3 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | cpuHost = x })) value.cpuHost

        4 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | cpuGpu = x })) value.cpuGpu

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | memUsed = x })) value.memUsed

        6 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | memTotal = x })) value.memTotal

        7 ->
            ModelTree.maybe tree_SystemInfo_Types_Usage (ModelTree.Put (\x -> ModelTree.apply put { value | elmMemory = x })) value.elmMemory

        _ ->
            ModelTree.maybe tree_SystemInfo_Types_Usage (ModelTree.Put (\x -> ModelTree.apply put { value | dataDisk = x })) value.dataDisk


tree_SystemInfo_Types_Tab put value =
    case value of
        SystemInfo.Types.ComputerTab ->
            ModelTree.variant "ComputerTab" 0 ModelTree.noChild names_SystemInfo_Types_Tab (choose_SystemInfo_Types_Tab put)

        SystemInfo.Types.DisplaysTab ->
            ModelTree.variant "DisplaysTab" 0 ModelTree.noChild names_SystemInfo_Types_Tab (choose_SystemInfo_Types_Tab put)

        SystemInfo.Types.ActiveTimeTab ->
            ModelTree.variant "ActiveTimeTab" 0 ModelTree.noChild names_SystemInfo_Types_Tab (choose_SystemInfo_Types_Tab put)


names_SystemInfo_Types_Tab =
    [ "ComputerTab"
    , "DisplaysTab"
    , "ActiveTimeTab"
    ]


choose_SystemInfo_Types_Tab put i =
    case i of
        0 ->
            ModelTree.apply put SystemInfo.Types.ComputerTab

        1 ->
            ModelTree.apply put SystemInfo.Types.DisplaysTab

        _ ->
            ModelTree.apply put SystemInfo.Types.ActiveTimeTab


tree_SystemInfo_Types_UiId put value =
    case value of
        SystemInfo.Types.RowsViewport ->
            ModelTree.variant "RowsViewport" 0 (args_SystemInfo_Types_UiId put value) names_SystemInfo_Types_UiId (choose_SystemInfo_Types_UiId put)

        SystemInfo.Types.TabButton _ ->
            ModelTree.variant "TabButton" 1 (args_SystemInfo_Types_UiId put value) names_SystemInfo_Types_UiId (choose_SystemInfo_Types_UiId put)

        SystemInfo.Types.DisplaysViewport ->
            ModelTree.variant "DisplaysViewport" 0 (args_SystemInfo_Types_UiId put value) names_SystemInfo_Types_UiId (choose_SystemInfo_Types_UiId put)

        SystemInfo.Types.DisplayBox _ ->
            ModelTree.variant "DisplayBox" 1 (args_SystemInfo_Types_UiId put value) names_SystemInfo_Types_UiId (choose_SystemInfo_Types_UiId put)

        SystemInfo.Types.SideBySideButton ->
            ModelTree.variant "SideBySideButton" 0 (args_SystemInfo_Types_UiId put value) names_SystemInfo_Types_UiId (choose_SystemInfo_Types_UiId put)

        SystemInfo.Types.ScaleButton _ _ ->
            ModelTree.variant "ScaleButton" 2 (args_SystemInfo_Types_UiId put value) names_SystemInfo_Types_UiId (choose_SystemInfo_Types_UiId put)

        SystemInfo.Types.ActiveTimeViewport ->
            ModelTree.variant "ActiveTimeViewport" 0 (args_SystemInfo_Types_UiId put value) names_SystemInfo_Types_UiId (choose_SystemInfo_Types_UiId put)

        SystemInfo.Types.PeriodButton _ ->
            ModelTree.variant "PeriodButton" 1 (args_SystemInfo_Types_UiId put value) names_SystemInfo_Types_UiId (choose_SystemInfo_Types_UiId put)

        SystemInfo.Types.EarlierButton ->
            ModelTree.variant "EarlierButton" 0 (args_SystemInfo_Types_UiId put value) names_SystemInfo_Types_UiId (choose_SystemInfo_Types_UiId put)

        SystemInfo.Types.LaterButton ->
            ModelTree.variant "LaterButton" 0 (args_SystemInfo_Types_UiId put value) names_SystemInfo_Types_UiId (choose_SystemInfo_Types_UiId put)

        SystemInfo.Types.DayBar _ ->
            ModelTree.variant "DayBar" 1 (args_SystemInfo_Types_UiId put value) names_SystemInfo_Types_UiId (choose_SystemInfo_Types_UiId put)


args_SystemInfo_Types_UiId put value i =
    case value of
        SystemInfo.Types.RowsViewport ->
            ModelTree.noChild i

        SystemInfo.Types.TabButton a0 ->
            tree_SystemInfo_Types_Tab (ModelTree.Put (\new -> ModelTree.apply put (SystemInfo.Types.TabButton new))) a0

        SystemInfo.Types.DisplaysViewport ->
            ModelTree.noChild i

        SystemInfo.Types.DisplayBox a0 ->
            tree_Display_Connector (ModelTree.Put (\new -> ModelTree.apply put (SystemInfo.Types.DisplayBox new))) a0

        SystemInfo.Types.SideBySideButton ->
            ModelTree.noChild i

        SystemInfo.Types.ScaleButton a0 a1 ->
            case i of
                0 ->
                    tree_Display_Connector (ModelTree.Put (\new -> ModelTree.apply put (SystemInfo.Types.ScaleButton new a1))) a0

                _ ->
                    ModelTree.maybe tree_Units_UiScale (ModelTree.Put (\new -> ModelTree.apply put (SystemInfo.Types.ScaleButton a0 new))) a1

        SystemInfo.Types.ActiveTimeViewport ->
            ModelTree.noChild i

        SystemInfo.Types.PeriodButton a0 ->
            tree_SystemInfo_Types_Period (ModelTree.Put (\new -> ModelTree.apply put (SystemInfo.Types.PeriodButton new))) a0

        SystemInfo.Types.EarlierButton ->
            ModelTree.noChild i

        SystemInfo.Types.LaterButton ->
            ModelTree.noChild i

        SystemInfo.Types.DayBar a0 ->
            tree_ActiveTime_Day (ModelTree.Put (\new -> ModelTree.apply put (SystemInfo.Types.DayBar new))) a0


names_SystemInfo_Types_UiId =
    [ "RowsViewport"
    , "DisplaysViewport"
    , "SideBySideButton"
    , "ActiveTimeViewport"
    , "EarlierButton"
    , "LaterButton"
    ]


choose_SystemInfo_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put SystemInfo.Types.RowsViewport

        1 ->
            ModelTree.apply put SystemInfo.Types.DisplaysViewport

        2 ->
            ModelTree.apply put SystemInfo.Types.SideBySideButton

        3 ->
            ModelTree.apply put SystemInfo.Types.ActiveTimeViewport

        4 ->
            ModelTree.apply put SystemInfo.Types.EarlierButton

        _ ->
            ModelTree.apply put SystemInfo.Types.LaterButton


tree_SystemInfo_Types_Usage put value =
    ModelTree.record [ "used", "total" ] (field_SystemInfo_Types_Usage put value)


field_SystemInfo_Types_Usage put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | used = x })) value.used

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | total = x })) value.total


tree_TextCursor_Cursor tree_id put value =
    ModelTree.record [ "scope", "start", "current", "column" ] (field_TextCursor_Cursor tree_id put value)


field_TextCursor_Cursor tree_id put value i =
    case i of
        0 ->
            ModelTree.maybe tree_id (ModelTree.Put (\x -> ModelTree.apply put { value | scope = x })) value.scope

        1 ->
            tree_TextCursor_Position (ModelTree.Put (\x -> ModelTree.apply put { value | start = x })) value.start

        2 ->
            tree_TextCursor_Position (ModelTree.Put (\x -> ModelTree.apply put { value | current = x })) value.current

        _ ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | column = x })) value.column


tree_TextCursor_Position put value =
    ModelTree.record [ "index", "offset", "string" ] (field_TextCursor_Position put value)


field_TextCursor_Position put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | index = x })) value.index

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | offset = x })) value.offset

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | string = x })) value.string


tree_TextInput_Click put value =
    ModelTree.record [ "time", "clicks", "index" ] (field_TextInput_Click put value)


field_TextInput_Click put value i =
    case i of
        0 ->
            ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | time = x })) value.time

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | clicks = x })) value.clicks

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | index = x })) value.index


tree_TextInput_Model put value =
    ModelTree.record [ "current", "undoHistory", "redoHistory", "lastClick" ] (field_TextInput_Model put value)


field_TextInput_Model put value i =
    case i of
        0 ->
            tree_TextInput_State (ModelTree.Put (\x -> ModelTree.apply put { value | current = x })) value.current

        1 ->
            ModelTree.list tree_TextInput_State (ModelTree.Put (\x -> ModelTree.apply put { value | undoHistory = x })) value.undoHistory

        2 ->
            ModelTree.list tree_TextInput_State (ModelTree.Put (\x -> ModelTree.apply put { value | redoHistory = x })) value.redoHistory

        _ ->
            ModelTree.maybe tree_TextInput_Click (ModelTree.Put (\x -> ModelTree.apply put { value | lastClick = x })) value.lastClick


tree_TextInput_State put value =
    ModelTree.record [ "cursorPosition", "cursorSize", "text" ] (field_TextInput_State put value)


field_TextInput_State put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | cursorPosition = x })) value.cursorPosition

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | cursorSize = x })) value.cursorSize

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text


tree_TextInput_Style put value =
    ModelTree.record [ "font", "fontSize", "width", "masked" ] (field_TextInput_Style put value)


field_TextInput_Style put value i =
    case i of
        0 ->
            tree_Sprite_Font (ModelTree.Put (\x -> ModelTree.apply put { value | font = x })) value.font

        1 ->
            tree_Sprite_FontSize (ModelTree.Put (\x -> ModelTree.apply put { value | fontSize = x })) value.fontSize

        2 ->
            ModelTree.quantity ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | width = x })) value.width

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | masked = x })) value.masked


tree_TextInputMultiline_Model put value =
    ModelTree.record [ "input", "offset", "target", "momentum", "bottom", "goalX", "grab", "scrollbarShown", "scrollbarWidened" ] (field_TextInputMultiline_Model put value)


field_TextInputMultiline_Model put value i =
    case i of
        0 ->
            tree_TextInput_Model (ModelTree.Put (\x -> ModelTree.apply put { value | input = x })) value.input

        1 ->
            ModelTree.quantity ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | offset = x })) value.offset

        2 ->
            ModelTree.quantity ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | target = x })) value.target

        3 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | momentum = x })) value.momentum

        4 ->
            ModelTree.quantity ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | bottom = x })) value.bottom

        5 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | goalX = x })) value.goalX

        6 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | grab = x })) value.grab

        7 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | scrollbarShown = x })) value.scrollbarShown

        _ ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | scrollbarWidened = x })) value.scrollbarWidened


tree_TextInputMultiline_Segment put value =
    ModelTree.record [ "text", "shown", "font", "color", "background", "decorations" ] (field_TextInputMultiline_Segment put value)


field_TextInputMultiline_Segment put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text

        1 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | shown = x })) value.shown

        2 ->
            tree_Sprite_Font (ModelTree.Put (\x -> ModelTree.apply put { value | font = x })) value.font

        3 ->
            ModelTree.opaqueTree "Color.Color" (ModelTree.Put (\x -> ModelTree.apply put { value | color = x })) value.color

        4 ->
            ModelTree.maybe (ModelTree.opaqueTree "Color.Color") (ModelTree.Put (\x -> ModelTree.apply put { value | background = x })) value.background

        _ ->
            ModelTree.list tree_Sprite_Decoration (ModelTree.Put (\x -> ModelTree.apply put { value | decorations = x })) value.decorations


tree_TextInputMultiline_Style put value =
    ModelTree.record [ "segments", "placeholder", "fontSize", "width", "minLines", "maxLines", "rowCount" ] (field_TextInputMultiline_Style put value)


field_TextInputMultiline_Style put value i =
    case i of
        0 ->
            ModelTree.list tree_TextInputMultiline_Segment (ModelTree.Put (\x -> ModelTree.apply put { value | segments = x })) value.segments

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | placeholder = x })) value.placeholder

        2 ->
            tree_Sprite_FontSize (ModelTree.Put (\x -> ModelTree.apply put { value | fontSize = x })) value.fontSize

        3 ->
            ModelTree.quantity ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | width = x })) value.width

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | minLines = x })) value.minLines

        5 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | maxLines = x })) value.maxLines

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | rowCount = x })) value.rowCount


tree_TicTacToe_Mark put value =
    case value of
        TicTacToe.X ->
            ModelTree.variant "X" 0 ModelTree.noChild names_TicTacToe_Mark (choose_TicTacToe_Mark put)

        TicTacToe.O ->
            ModelTree.variant "O" 0 ModelTree.noChild names_TicTacToe_Mark (choose_TicTacToe_Mark put)


names_TicTacToe_Mark =
    [ "X"
    , "O"
    ]


choose_TicTacToe_Mark put i =
    case i of
        0 ->
            ModelTree.apply put TicTacToe.X

        _ ->
            ModelTree.apply put TicTacToe.O


tree_TicTacToe_Model put value =
    ModelTree.record [ "squares", "next" ] (field_TicTacToe_Model put value)


field_TicTacToe_Model put value i =
    case i of
        0 ->
            ModelTree.list (ModelTree.maybe tree_TicTacToe_Mark) (ModelTree.Put (\x -> ModelTree.apply put { value | squares = x })) value.squares

        _ ->
            tree_TicTacToe_Mark (ModelTree.Put (\x -> ModelTree.apply put { value | next = x })) value.next


tree_TicTacToe_Types_UiId put value =
    case value of
        TicTacToe.Types.Square _ ->
            ModelTree.variant "Square" 1 (args_TicTacToe_Types_UiId put value) names_TicTacToe_Types_UiId (choose_TicTacToe_Types_UiId put)

        TicTacToe.Types.NewGameButton ->
            ModelTree.variant "NewGameButton" 0 (args_TicTacToe_Types_UiId put value) names_TicTacToe_Types_UiId (choose_TicTacToe_Types_UiId put)


args_TicTacToe_Types_UiId put value i =
    case value of
        TicTacToe.Types.Square a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (TicTacToe.Types.Square new))) a0

        TicTacToe.Types.NewGameButton ->
            ModelTree.noChild i


names_TicTacToe_Types_UiId =
    [ "NewGameButton"
    ]


choose_TicTacToe_Types_UiId put _ =
    ModelTree.apply put TicTacToe.Types.NewGameButton


tree_TypeCheck_Run_DeclarationsJob put value =
    ModelTree.record [ "text", "imports", "names" ] (field_TypeCheck_Run_DeclarationsJob put value)


field_TypeCheck_Run_DeclarationsJob put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text

        1 ->
            ModelTree.list (ModelTree.tuple2 ModelTree.string ModelTree.bytes) (ModelTree.Put (\x -> ModelTree.apply put { value | imports = x })) value.imports

        _ ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | names = x })) value.names


tree_TypeCheck_Run_Job put value =
    ModelTree.record [ "text", "imports", "fields" ] (field_TypeCheck_Run_Job put value)


field_TypeCheck_Run_Job put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text

        1 ->
            ModelTree.list (ModelTree.tuple2 ModelTree.string ModelTree.bytes) (ModelTree.Put (\x -> ModelTree.apply put { value | imports = x })) value.imports

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | fields = x })) value.fields


tree_TypeCheck_Run_Problem put value =
    ModelTree.record [ "title", "startLine", "startColumn", "endLine", "endColumn", "message" ] (field_TypeCheck_Run_Problem put value)


field_TypeCheck_Run_Problem put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | startLine = x })) value.startLine

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | startColumn = x })) value.startColumn

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | endLine = x })) value.endLine

        4 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | endColumn = x })) value.endColumn

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | message = x })) value.message


tree_TypeCheck_Run_RulesJob put value =
    ModelTree.record [ "collected", "shown" ] (field_TypeCheck_Run_RulesJob put value)


field_TypeCheck_Run_RulesJob put value i =
    case i of
        0 ->
            ModelTree.list (ModelTree.tuple2 ModelTree.string tree_Rules_Run_Collected) (ModelTree.Put (\x -> ModelTree.apply put { value | collected = x })) value.collected

        _ ->
            ModelTree.maybe (\put1 value1 -> ModelTree.fields [ ( "module_", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | module_ = x1 })) value1.module_ ), ( "text", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | text = x1 })) value1.text ), ( "imports", \() -> ModelTree.list (ModelTree.tuple2 ModelTree.string ModelTree.bytes) (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | imports = x1 })) value1.imports ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | shown = x })) value.shown


tree_TypeCheck_Saved_Check put value =
    ModelTree.record [ "revision", "problems", "inferred", "rules" ] (field_TypeCheck_Saved_Check put value)


field_TypeCheck_Saved_Check put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | revision = x })) value.revision

        1 ->
            ModelTree.list tree_TypeCheck_Run_Problem (ModelTree.Put (\x -> ModelTree.apply put { value | problems = x })) value.problems

        2 ->
            ModelTree.dict ModelTree.string tree_Code_Annotate_Inferred (ModelTree.Put (\x -> ModelTree.apply put { value | inferred = x })) value.inferred

        _ ->
            tree_TypeCheck_Saved_RulesCheck (ModelTree.Put (\x -> ModelTree.apply put { value | rules = x })) value.rules


tree_TypeCheck_Saved_Module put value =
    ModelTree.record [ "hash", "length", "imports", "stamp", "interface", "aliases", "collected", "problems" ] (field_TypeCheck_Saved_Module put value)


field_TypeCheck_Saved_Module put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | hash = x })) value.hash

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | length = x })) value.length

        2 ->
            ModelTree.list ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | imports = x })) value.imports

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | stamp = x })) value.stamp

        4 ->
            ModelTree.bytes (ModelTree.Put (\x -> ModelTree.apply put { value | interface = x })) value.interface

        5 ->
            ModelTree.list tree_Code_Fields_KnownAlias (ModelTree.Put (\x -> ModelTree.apply put { value | aliases = x })) value.aliases

        6 ->
            ModelTree.maybe tree_Rules_Run_Collected (ModelTree.Put (\x -> ModelTree.apply put { value | collected = x })) value.collected

        _ ->
            ModelTree.list tree_TypeCheck_Run_Problem (ModelTree.Put (\x -> ModelTree.apply put { value | problems = x })) value.problems


tree_TypeCheck_Saved_Modules put value =
    ModelTree.record [ "version", "stamps", "modules" ] (field_TypeCheck_Saved_Modules put value)


field_TypeCheck_Saved_Modules put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | version = x })) value.version

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | stamps = x })) value.stamps

        _ ->
            ModelTree.dict ModelTree.string tree_TypeCheck_Saved_Module (ModelTree.Put (\x -> ModelTree.apply put { value | modules = x })) value.modules


tree_TypeCheck_Saved_RulesCheck put value =
    case value of
        TypeCheck.Saved.RulesWaiting _ ->
            ModelTree.variant "RulesWaiting" 1 (args_TypeCheck_Saved_RulesCheck put value) [] (ModelTree.unchanged put value)

        TypeCheck.Saved.RulesDone _ ->
            ModelTree.variant "RulesDone" 1 (args_TypeCheck_Saved_RulesCheck put value) [] (ModelTree.unchanged put value)


args_TypeCheck_Saved_RulesCheck put value i =
    case value of
        TypeCheck.Saved.RulesWaiting a0 ->
            tree_Rules_Run_Collected (ModelTree.Put (\new -> ModelTree.apply put (TypeCheck.Saved.RulesWaiting new))) a0

        TypeCheck.Saved.RulesDone a0 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (TypeCheck.Saved.RulesDone new))) a0


tree_TypeCheck_Saved_Saved put value =
    ModelTree.record [ "commit", "modules", "results" ] (field_TypeCheck_Saved_Saved put value)


field_TypeCheck_Saved_Saved put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | commit = x })) value.commit

        1 ->
            tree_TypeCheck_Saved_Modules (ModelTree.Put (\x -> ModelTree.apply put { value | modules = x })) value.modules

        _ ->
            ModelTree.dict ModelTree.string tree_TypeCheck_Saved_Check (ModelTree.Put (\x -> ModelTree.apply put { value | results = x })) value.results


tree_Ui_ButtonPress put value =
    ModelTree.record [ "buttonDown" ] (field_Ui_ButtonPress put value)


field_Ui_ButtonPress put value _ =
    ModelTree.maybe (ModelTree.tuple2 ModelTree.posix tree_Coord_Coord) (ModelTree.Put (\x -> ModelTree.apply put { value | buttonDown = x })) value.buttonDown


tree_Ui_ElementCompact put value =
    case value of
        Ui.CompactTextInput _ ->
            ModelTree.variant "CompactTextInput" 1 (args_Ui_ElementCompact put value) names_Ui_ElementCompact (choose_Ui_ElementCompact put)

        Ui.CompactTextInputMultiline _ ->
            ModelTree.variant "CompactTextInputMultiline" 1 (args_Ui_ElementCompact put value) names_Ui_ElementCompact (choose_Ui_ElementCompact put)

        Ui.CompactCodeEditor _ ->
            ModelTree.variant "CompactCodeEditor" 1 (args_Ui_ElementCompact put value) names_Ui_ElementCompact (choose_Ui_ElementCompact put)

        Ui.CompactText _ ->
            ModelTree.variant "CompactText" 1 (args_Ui_ElementCompact put value) names_Ui_ElementCompact (choose_Ui_ElementCompact put)

        Ui.CompactButton _ _ ->
            ModelTree.variant "CompactButton" 2 (args_Ui_ElementCompact put value) names_Ui_ElementCompact (choose_Ui_ElementCompact put)

        Ui.CompactRow _ _ ->
            ModelTree.variant "CompactRow" 2 (args_Ui_ElementCompact put value) names_Ui_ElementCompact (choose_Ui_ElementCompact put)

        Ui.CompactColumn _ _ ->
            ModelTree.variant "CompactColumn" 2 (args_Ui_ElementCompact put value) names_Ui_ElementCompact (choose_Ui_ElementCompact put)

        Ui.CompactSingle _ _ ->
            ModelTree.variant "CompactSingle" 2 (args_Ui_ElementCompact put value) names_Ui_ElementCompact (choose_Ui_ElementCompact put)

        Ui.CompactInFront _ _ ->
            ModelTree.variant "CompactInFront" 2 (args_Ui_ElementCompact put value) names_Ui_ElementCompact (choose_Ui_ElementCompact put)

        Ui.CompactQuads _ ->
            ModelTree.variant "CompactQuads" 1 (args_Ui_ElementCompact put value) names_Ui_ElementCompact (choose_Ui_ElementCompact put)

        Ui.CompactPicture _ ->
            ModelTree.variant "CompactPicture" 1 (args_Ui_ElementCompact put value) names_Ui_ElementCompact (choose_Ui_ElementCompact put)

        Ui.CompactEmpty ->
            ModelTree.variant "CompactEmpty" 0 (args_Ui_ElementCompact put value) names_Ui_ElementCompact (choose_Ui_ElementCompact put)

        Ui.CompactViewport _ _ ->
            ModelTree.variant "CompactViewport" 2 (args_Ui_ElementCompact put value) names_Ui_ElementCompact (choose_Ui_ElementCompact put)


args_Ui_ElementCompact put value i =
    case value of
        Ui.CompactTextInput a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "state", \() -> tree_TextInput_Model (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | state = x1 })) value1.state ), ( "style", \() -> tree_TextInput_Style (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | style = x1 })) value1.style ), ( "isValid", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | isValid = x1 })) value1.isValid ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactTextInput new))) a0

        Ui.CompactTextInputMultiline a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "state", \() -> tree_TextInputMultiline_Model (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | state = x1 })) value1.state ), ( "style", \() -> tree_TextInputMultiline_Style (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | style = x1 })) value1.style ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactTextInputMultiline new))) a0

        Ui.CompactCodeEditor a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "state", \() -> tree_CodeEditor_Model (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | state = x1 })) value1.state ), ( "style", \() -> tree_CodeEditor_Style (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | style = x1 })) value1.style ), ( "underlines", \() -> tree_CodeEditor_Underlines (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | underlines = x1 })) value1.underlines ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactCodeEditor new))) a0

        Ui.CompactText a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "fontSize", \() -> tree_Sprite_FontSize (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | fontSize = x1 })) value1.fontSize ), ( "segments", \() -> ModelTree.list tree_Sprite_Segment (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | segments = x1 })) value1.segments ), ( "cachedSize", \() -> tree_Coord_Coord (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | cachedSize = x1 })) value1.cachedSize ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactText new))) a0

        Ui.CompactButton a0 a1 ->
            case i of
                0 ->
                    (\put1 value1 -> ModelTree.fields [ ( "state", \() -> tree_Ui_ButtonPress (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | state = x1 })) value1.state ), ( "pad", \() -> tree_Ui_Padding (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | pad = x1 })) value1.pad ), ( "style", \() -> tree_Ui_Style (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | style = x1 })) value1.style ), ( "borderAndFillFocus", \() -> tree_Ui_Style (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | borderAndFillFocus = x1 })) value1.borderAndFillFocus ), ( "borderAndFillHover", \() -> tree_Ui_Style (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | borderAndFillHover = x1 })) value1.borderAndFillHover ), ( "cachedSize", \() -> tree_Coord_Coord (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | cachedSize = x1 })) value1.cachedSize ), ( "inFront", \() -> ModelTree.list tree_Ui_NodeId (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | inFront = x1 })) value1.inFront ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactButton new a1))) a0

                _ ->
                    tree_Ui_NodeId (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactButton a0 new))) a1

        Ui.CompactRow a0 a1 ->
            case i of
                0 ->
                    tree_Ui_RowColumn (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactRow new a1))) a0

                _ ->
                    ModelTree.list tree_Ui_NodeId (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactRow a0 new))) a1

        Ui.CompactColumn a0 a1 ->
            case i of
                0 ->
                    tree_Ui_RowColumn (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactColumn new a1))) a0

                _ ->
                    ModelTree.list tree_Ui_NodeId (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactColumn a0 new))) a1

        Ui.CompactSingle a0 a1 ->
            case i of
                0 ->
                    (\put1 value1 -> ModelTree.fields [ ( "pad", \() -> tree_Ui_Padding (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | pad = x1 })) value1.pad ), ( "style", \() -> tree_Ui_Style (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | style = x1 })) value1.style ), ( "cachedSize", \() -> tree_Coord_Coord (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | cachedSize = x1 })) value1.cachedSize ), ( "hasId", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | hasId = x1 })) value1.hasId ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactSingle new a1))) a0

                _ ->
                    tree_Ui_NodeId (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactSingle a0 new))) a1

        Ui.CompactInFront a0 a1 ->
            case i of
                0 ->
                    (\put1 value1 -> ModelTree.fields [ ( "cachedSize", \() -> tree_Coord_Coord (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | cachedSize = x1 })) value1.cachedSize ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactInFront new a1))) a0

                _ ->
                    ModelTree.list (ModelTree.tuple2 tree_Coord_Coord tree_Ui_NodeId) (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactInFront a0 new))) a1

        Ui.CompactQuads a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "size", \() -> tree_Coord_Coord (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | size = x1 })) value1.size ), ( "triangles", \() -> ModelTree.list (ModelTree.opaqueTree "Sprite.Triangle") (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | triangles = x1 })) value1.triangles ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactQuads new))) a0

        Ui.CompactPicture a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "size", \() -> tree_Coord_Coord (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | size = x1 })) value1.size ), ( "scale", \() -> (\put2 value2 -> ModelTree.fields [ ( "across", \() -> ModelTree.float (ModelTree.Put (\x2 -> ModelTree.apply put2 { value2 | across = x2 })) value2.across ), ( "down", \() -> ModelTree.float (ModelTree.Put (\x2 -> ModelTree.apply put2 { value2 | down = x2 })) value2.down ) ]) (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | scale = x1 })) value1.scale ), ( "image", \() -> tree_Image_Image (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | image = x1 })) value1.image ), ( "sampling", \() -> tree_Sprite_Sampling (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | sampling = x1 })) value1.sampling ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactPicture new))) a0

        Ui.CompactEmpty ->
            ModelTree.noChild i

        Ui.CompactViewport a0 a1 ->
            case i of
                0 ->
                    (\put1 value1 -> ModelTree.fields [ ( "state", \() -> tree_Ui_ViewportModel (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | state = x1 })) value1.state ), ( "viewportHeight", \() -> ModelTree.quantity ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | viewportHeight = x1 })) value1.viewportHeight ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactViewport new a1))) a0

                _ ->
                    tree_Ui_NodeId (ModelTree.Put (\new -> ModelTree.apply put (Ui.CompactViewport a0 new))) a1


names_Ui_ElementCompact =
    [ "CompactEmpty"
    ]


choose_Ui_ElementCompact put _ =
    ModelTree.apply put Ui.CompactEmpty


tree_Ui_Frame put value =
    ModelTree.record [ "time", "uiScale", "root" ] (field_Ui_Frame put value)


field_Ui_Frame put value i =
    case i of
        0 ->
            ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | time = x })) value.time

        1 ->
            tree_Units_UiScale (ModelTree.Put (\x -> ModelTree.apply put { value | uiScale = x })) value.uiScale

        _ ->
            tree_Ui_NodeId (ModelTree.Put (\x -> ModelTree.apply put { value | root = x })) value.root


tree_Ui_Model tree_id put value =
    ModelTree.record [ "focus", "uiState", "mouseStill" ] (field_Ui_Model tree_id put value)


field_Ui_Model tree_id put value i =
    case i of
        0 ->
            ModelTree.maybe tree_id (ModelTree.Put (\x -> ModelTree.apply put { value | focus = x })) value.focus

        1 ->
            ModelTree.opaqueTree "Ui.UiState" (ModelTree.Put (\x -> ModelTree.apply put { value | uiState = x })) value.uiState

        _ ->
            (\put1 value1 -> ModelTree.fields [ ( "at", \() -> tree_Coord_Coord (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | at = x1 })) value1.at ), ( "seconds", \() -> ModelTree.quantity ModelTree.float (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | seconds = x1 })) value1.seconds ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | mouseStill = x })) value.mouseStill


tree_Ui_NodeId put value =
    ModelTree.int put value


tree_Ui_Padding put value =
    ModelTree.record [ "top", "bottom", "left", "right" ] (field_Ui_Padding put value)


field_Ui_Padding put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | top = x })) value.top

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | bottom = x })) value.bottom

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | left = x })) value.left

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | right = x })) value.right


tree_Ui_RowColumn put value =
    ModelTree.record [ "gap", "cachedSize" ] (field_Ui_RowColumn put value)


field_Ui_RowColumn put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | gap = x })) value.gap

        _ ->
            tree_Coord_Coord (ModelTree.Put (\x -> ModelTree.apply put { value | cachedSize = x })) value.cachedSize


tree_Ui_ScreenRecording put value =
    ModelTree.record [ "nodes", "frames" ] (field_Ui_ScreenRecording put value)


field_Ui_ScreenRecording put value i =
    case i of
        0 ->
            ModelTree.interner tree_Ui_ElementCompact (ModelTree.Put (\x -> ModelTree.apply put { value | nodes = x })) value.nodes

        _ ->
            ModelTree.opaqueTree "NonemptyArray.NonemptyArray" (ModelTree.Put (\x -> ModelTree.apply put { value | frames = x })) value.frames


tree_Ui_Source put value =
    ModelTree.record [ "module_", "line", "function" ] (field_Ui_Source put value)


field_Ui_Source put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | module_ = x })) value.module_

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | line = x })) value.line

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | function = x })) value.function


tree_Ui_Style put value =
    case value of
        Ui.NoBorderOrFill ->
            ModelTree.variant "NoBorderOrFill" 0 (args_Ui_Style put value) names_Ui_Style (choose_Ui_Style put)

        Ui.BorderOnly _ ->
            ModelTree.variant "BorderOnly" 1 (args_Ui_Style put value) names_Ui_Style (choose_Ui_Style put)

        Ui.FillOnly _ ->
            ModelTree.variant "FillOnly" 1 (args_Ui_Style put value) names_Ui_Style (choose_Ui_Style put)

        Ui.BorderAndFill _ ->
            ModelTree.variant "BorderAndFill" 1 (args_Ui_Style put value) names_Ui_Style (choose_Ui_Style put)

        Ui.BorderFillAndDots _ ->
            ModelTree.variant "BorderFillAndDots" 1 (args_Ui_Style put value) names_Ui_Style (choose_Ui_Style put)


args_Ui_Style put value i =
    case value of
        Ui.NoBorderOrFill ->
            ModelTree.noChild i

        Ui.BorderOnly a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "borderWidth", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | borderWidth = x1 })) value1.borderWidth ), ( "borderColor", \() -> ModelTree.opaqueTree "Color.Color" (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | borderColor = x1 })) value1.borderColor ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Ui.BorderOnly new))) a0

        Ui.FillOnly a0 ->
            ModelTree.opaqueTree "Color.Color" (ModelTree.Put (\new -> ModelTree.apply put (Ui.FillOnly new))) a0

        Ui.BorderAndFill a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "borderWidth", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | borderWidth = x1 })) value1.borderWidth ), ( "borderColor", \() -> ModelTree.opaqueTree "Color.Color" (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | borderColor = x1 })) value1.borderColor ), ( "fillColor", \() -> ModelTree.opaqueTree "Color.Color" (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | fillColor = x1 })) value1.fillColor ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Ui.BorderAndFill new))) a0

        Ui.BorderFillAndDots a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "borderWidth", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | borderWidth = x1 })) value1.borderWidth ), ( "borderColor", \() -> ModelTree.opaqueTree "Color.Color" (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | borderColor = x1 })) value1.borderColor ), ( "fillColor", \() -> ModelTree.opaqueTree "Color.Color" (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | fillColor = x1 })) value1.fillColor ), ( "dotColor", \() -> ModelTree.opaqueTree "Color.Color" (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | dotColor = x1 })) value1.dotColor ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Ui.BorderFillAndDots new))) a0


names_Ui_Style =
    [ "NoBorderOrFill"
    ]


choose_Ui_Style put _ =
    ModelTree.apply put Ui.NoBorderOrFill


tree_Ui_ViewportModel put value =
    ModelTree.record [ "offset", "target", "momentum", "bottom", "grab", "scrollbarShown", "scrollbarWidened" ] (field_Ui_ViewportModel put value)


field_Ui_ViewportModel put value i =
    case i of
        0 ->
            ModelTree.quantity ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | offset = x })) value.offset

        1 ->
            ModelTree.quantity ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | target = x })) value.target

        2 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | momentum = x })) value.momentum

        3 ->
            ModelTree.quantity ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | bottom = x })) value.bottom

        4 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | grab = x })) value.grab

        5 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | scrollbarShown = x })) value.scrollbarShown

        _ ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | scrollbarWidened = x })) value.scrollbarWidened


tree_UiId_App put value =
    case value of
        UiId.AboutApp ->
            ModelTree.variant "AboutApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.NewsApp ->
            ModelTree.variant "NewsApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.HackerNewsApp ->
            ModelTree.variant "HackerNewsApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.EmailApp ->
            ModelTree.variant "EmailApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.WebViewerApp ->
            ModelTree.variant "WebViewerApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.AsciiCollabApp ->
            ModelTree.variant "AsciiCollabApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.CalculatorApp ->
            ModelTree.variant "CalculatorApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.TicTacToeApp ->
            ModelTree.variant "TicTacToeApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.PaintApp ->
            ModelTree.variant "PaintApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.VectorEditorApp ->
            ModelTree.variant "VectorEditorApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.EditorApp ->
            ModelTree.variant "EditorApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.CodeApp ->
            ModelTree.variant "CodeApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.MediaViewerApp ->
            ModelTree.variant "MediaViewerApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.InstallApp ->
            ModelTree.variant "InstallApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.GitApp ->
            ModelTree.variant "GitApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.ModelViewerApp ->
            ModelTree.variant "ModelViewerApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.MidiViewerApp ->
            ModelTree.variant "MidiViewerApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.SystemInfoApp ->
            ModelTree.variant "SystemInfoApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.NetworkApp ->
            ModelTree.variant "NetworkApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.WeatherApp ->
            ModelTree.variant "WeatherApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.ChessApp ->
            ModelTree.variant "ChessApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.BlueskyApp ->
            ModelTree.variant "BlueskyApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.BlogsApp ->
            ModelTree.variant "BlogsApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.RedditApp ->
            ModelTree.variant "RedditApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.GameBoyApp ->
            ModelTree.variant "GameBoyApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.WorldMapApp ->
            ModelTree.variant "WorldMapApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.WikipediaApp ->
            ModelTree.variant "WikipediaApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.MusicApp ->
            ModelTree.variant "MusicApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.SpreadsheetApp ->
            ModelTree.variant "SpreadsheetApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.SyncthingApp ->
            ModelTree.variant "SyncthingApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.AtChatApp ->
            ModelTree.variant "AtChatApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.CalendarApp ->
            ModelTree.variant "CalendarApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.YouTubeApp ->
            ModelTree.variant "YouTubeApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.GoGameApp ->
            ModelTree.variant "GoGameApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)

        UiId.DoomApp ->
            ModelTree.variant "DoomApp" 0 ModelTree.noChild names_UiId_App (choose_UiId_App put)


names_UiId_App =
    [ "AboutApp"
    , "NewsApp"
    , "HackerNewsApp"
    , "EmailApp"
    , "WebViewerApp"
    , "AsciiCollabApp"
    , "CalculatorApp"
    , "TicTacToeApp"
    , "PaintApp"
    , "VectorEditorApp"
    , "EditorApp"
    , "CodeApp"
    , "MediaViewerApp"
    , "InstallApp"
    , "GitApp"
    , "ModelViewerApp"
    , "MidiViewerApp"
    , "SystemInfoApp"
    , "NetworkApp"
    , "WeatherApp"
    , "ChessApp"
    , "BlueskyApp"
    , "BlogsApp"
    , "RedditApp"
    , "GameBoyApp"
    , "WorldMapApp"
    , "WikipediaApp"
    , "MusicApp"
    , "SpreadsheetApp"
    , "SyncthingApp"
    , "AtChatApp"
    , "CalendarApp"
    , "YouTubeApp"
    , "GoGameApp"
    , "DoomApp"
    ]


choose_UiId_App put i =
    case i of
        0 ->
            ModelTree.apply put UiId.AboutApp

        1 ->
            ModelTree.apply put UiId.NewsApp

        2 ->
            ModelTree.apply put UiId.HackerNewsApp

        3 ->
            ModelTree.apply put UiId.EmailApp

        4 ->
            ModelTree.apply put UiId.WebViewerApp

        5 ->
            ModelTree.apply put UiId.AsciiCollabApp

        6 ->
            ModelTree.apply put UiId.CalculatorApp

        7 ->
            ModelTree.apply put UiId.TicTacToeApp

        8 ->
            ModelTree.apply put UiId.PaintApp

        9 ->
            ModelTree.apply put UiId.VectorEditorApp

        10 ->
            ModelTree.apply put UiId.EditorApp

        11 ->
            ModelTree.apply put UiId.CodeApp

        12 ->
            ModelTree.apply put UiId.MediaViewerApp

        13 ->
            ModelTree.apply put UiId.InstallApp

        14 ->
            ModelTree.apply put UiId.GitApp

        15 ->
            ModelTree.apply put UiId.ModelViewerApp

        16 ->
            ModelTree.apply put UiId.MidiViewerApp

        17 ->
            ModelTree.apply put UiId.SystemInfoApp

        18 ->
            ModelTree.apply put UiId.NetworkApp

        19 ->
            ModelTree.apply put UiId.WeatherApp

        20 ->
            ModelTree.apply put UiId.ChessApp

        21 ->
            ModelTree.apply put UiId.BlueskyApp

        22 ->
            ModelTree.apply put UiId.BlogsApp

        23 ->
            ModelTree.apply put UiId.RedditApp

        24 ->
            ModelTree.apply put UiId.GameBoyApp

        25 ->
            ModelTree.apply put UiId.WorldMapApp

        26 ->
            ModelTree.apply put UiId.WikipediaApp

        27 ->
            ModelTree.apply put UiId.MusicApp

        28 ->
            ModelTree.apply put UiId.SpreadsheetApp

        29 ->
            ModelTree.apply put UiId.SyncthingApp

        30 ->
            ModelTree.apply put UiId.AtChatApp

        31 ->
            ModelTree.apply put UiId.CalendarApp

        32 ->
            ModelTree.apply put UiId.YouTubeApp

        33 ->
            ModelTree.apply put UiId.GoGameApp

        _ ->
            ModelTree.apply put UiId.DoomApp


tree_UiId_UiId put value =
    case value of
        UiId.SystemInfo _ ->
            ModelTree.variant "SystemInfo" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Editor _ ->
            ModelTree.variant "Editor" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Weather _ ->
            ModelTree.variant "Weather" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.PowerOffButton ->
            ModelTree.variant "PowerOffButton" 0 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.RestartButton ->
            ModelTree.variant "RestartButton" 0 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.ConfirmPowerButton ->
            ModelTree.variant "ConfirmPowerButton" 0 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.CancelPowerButton ->
            ModelTree.variant "CancelPowerButton" 0 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.RetryJobButton _ ->
            ModelTree.variant "RetryJobButton" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.StopJobButton _ ->
            ModelTree.variant "StopJobButton" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.NotificationButton _ ->
            ModelTree.variant "NotificationButton" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.BrightnessDownButton ->
            ModelTree.variant "BrightnessDownButton" 0 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.BrightnessUpButton ->
            ModelTree.variant "BrightnessUpButton" 0 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.VolumeDownButton ->
            ModelTree.variant "VolumeDownButton" 0 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.VolumeUpButton ->
            ModelTree.variant "VolumeUpButton" 0 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.MuteButton ->
            ModelTree.variant "MuteButton" 0 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.TestSoundButton ->
            ModelTree.variant "TestSoundButton" 0 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.OlderSoundDriverButton ->
            ModelTree.variant "OlderSoundDriverButton" 0 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Network _ ->
            ModelTree.variant "Network" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Calculator _ ->
            ModelTree.variant "Calculator" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.TicTacToe _ ->
            ModelTree.variant "TicTacToe" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Paint _ ->
            ModelTree.variant "Paint" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Code _ ->
            ModelTree.variant "Code" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.News _ ->
            ModelTree.variant "News" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.HackerNews _ ->
            ModelTree.variant "HackerNews" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.AsciiCollab _ ->
            ModelTree.variant "AsciiCollab" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Email _ ->
            ModelTree.variant "Email" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.WebViewer _ ->
            ModelTree.variant "WebViewer" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.MediaViewer _ ->
            ModelTree.variant "MediaViewer" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Install _ ->
            ModelTree.variant "Install" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Git _ ->
            ModelTree.variant "Git" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.ModelViewer _ ->
            ModelTree.variant "ModelViewer" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.MidiViewer _ ->
            ModelTree.variant "MidiViewer" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.VectorEditor _ ->
            ModelTree.variant "VectorEditor" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Chess _ ->
            ModelTree.variant "Chess" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Bluesky _ ->
            ModelTree.variant "Bluesky" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Blogs _ ->
            ModelTree.variant "Blogs" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Reddit _ ->
            ModelTree.variant "Reddit" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.GameBoy _ ->
            ModelTree.variant "GameBoy" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.WorldMap _ ->
            ModelTree.variant "WorldMap" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Wikipedia _ ->
            ModelTree.variant "Wikipedia" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Music _ ->
            ModelTree.variant "Music" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Spreadsheet _ ->
            ModelTree.variant "Spreadsheet" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Syncthing _ ->
            ModelTree.variant "Syncthing" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.AtChat _ ->
            ModelTree.variant "AtChat" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Replay _ ->
            ModelTree.variant "Replay" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Calendar _ ->
            ModelTree.variant "Calendar" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.SaveablePicture _ ->
            ModelTree.variant "SaveablePicture" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.SavePictureButton _ ->
            ModelTree.variant "SavePictureButton" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.PictureZoomOverlay ->
            ModelTree.variant "PictureZoomOverlay" 0 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.FilePicker _ ->
            ModelTree.variant "FilePicker" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.YouTube _ ->
            ModelTree.variant "YouTube" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.GoGame _ ->
            ModelTree.variant "GoGame" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Doom _ ->
            ModelTree.variant "Doom" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.UiSourceMapLine _ ->
            ModelTree.variant "UiSourceMapLine" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.Lazy _ ->
            ModelTree.variant "Lazy" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.AppFrame _ ->
            ModelTree.variant "AppFrame" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.AppListOverlay ->
            ModelTree.variant "AppListOverlay" 0 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.AppListStart _ ->
            ModelTree.variant "AppListStart" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.AppListPanel ->
            ModelTree.variant "AppListPanel" 0 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.WindowCloseButton _ ->
            ModelTree.variant "WindowCloseButton" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.WindowCloseOthersButton _ ->
            ModelTree.variant "WindowCloseOthersButton" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.WindowMuteButton _ ->
            ModelTree.variant "WindowMuteButton" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.WindowVolumeSlider _ ->
            ModelTree.variant "WindowVolumeSlider" 1 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)

        UiId.AppListText ->
            ModelTree.variant "AppListText" 0 (args_UiId_UiId put value) names_UiId_UiId (choose_UiId_UiId put)


args_UiId_UiId put value i =
    case value of
        UiId.SystemInfo a0 ->
            tree_SystemInfo_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.SystemInfo new))) a0

        UiId.Editor a0 ->
            tree_Editor_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Editor new))) a0

        UiId.Weather a0 ->
            tree_Weather_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Weather new))) a0

        UiId.PowerOffButton ->
            ModelTree.noChild i

        UiId.RestartButton ->
            ModelTree.noChild i

        UiId.ConfirmPowerButton ->
            ModelTree.noChild i

        UiId.CancelPowerButton ->
            ModelTree.noChild i

        UiId.RetryJobButton a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (UiId.RetryJobButton new))) a0

        UiId.StopJobButton a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (UiId.StopJobButton new))) a0

        UiId.NotificationButton a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (UiId.NotificationButton new))) a0

        UiId.BrightnessDownButton ->
            ModelTree.noChild i

        UiId.BrightnessUpButton ->
            ModelTree.noChild i

        UiId.VolumeDownButton ->
            ModelTree.noChild i

        UiId.VolumeUpButton ->
            ModelTree.noChild i

        UiId.MuteButton ->
            ModelTree.noChild i

        UiId.TestSoundButton ->
            ModelTree.noChild i

        UiId.OlderSoundDriverButton ->
            ModelTree.noChild i

        UiId.Network a0 ->
            tree_Network_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Network new))) a0

        UiId.Calculator a0 ->
            tree_Calculator_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Calculator new))) a0

        UiId.TicTacToe a0 ->
            tree_TicTacToe_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.TicTacToe new))) a0

        UiId.Paint a0 ->
            tree_Paint_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Paint new))) a0

        UiId.Code a0 ->
            tree_Code_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Code new))) a0

        UiId.News a0 ->
            tree_News_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.News new))) a0

        UiId.HackerNews a0 ->
            tree_HackerNews_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.HackerNews new))) a0

        UiId.AsciiCollab a0 ->
            tree_AsciiCollab_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.AsciiCollab new))) a0

        UiId.Email a0 ->
            tree_Email_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Email new))) a0

        UiId.WebViewer a0 ->
            tree_WebViewer_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.WebViewer new))) a0

        UiId.MediaViewer a0 ->
            tree_MediaViewer_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.MediaViewer new))) a0

        UiId.Install a0 ->
            tree_Install_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Install new))) a0

        UiId.Git a0 ->
            tree_Git_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Git new))) a0

        UiId.ModelViewer a0 ->
            tree_ModelViewer_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.ModelViewer new))) a0

        UiId.MidiViewer a0 ->
            tree_MidiViewer_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.MidiViewer new))) a0

        UiId.VectorEditor a0 ->
            tree_VectorEditor_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.VectorEditor new))) a0

        UiId.Chess a0 ->
            tree_Chess_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Chess new))) a0

        UiId.Bluesky a0 ->
            tree_Bluesky_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Bluesky new))) a0

        UiId.Blogs a0 ->
            tree_Blogs_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Blogs new))) a0

        UiId.Reddit a0 ->
            tree_Reddit_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Reddit new))) a0

        UiId.GameBoy a0 ->
            tree_GameBoy_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.GameBoy new))) a0

        UiId.WorldMap a0 ->
            tree_WorldMap_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.WorldMap new))) a0

        UiId.Wikipedia a0 ->
            tree_Wikipedia_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Wikipedia new))) a0

        UiId.Music a0 ->
            tree_Music_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Music new))) a0

        UiId.Spreadsheet a0 ->
            tree_Spreadsheet_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Spreadsheet new))) a0

        UiId.Syncthing a0 ->
            tree_Syncthing_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Syncthing new))) a0

        UiId.AtChat a0 ->
            tree_AtChat_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.AtChat new))) a0

        UiId.Replay a0 ->
            tree_Replay_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Replay new))) a0

        UiId.Calendar a0 ->
            tree_Calendar_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Calendar new))) a0

        UiId.SaveablePicture a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "address", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | address = x1 })) value1.address ), ( "description", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | description = x1 })) value1.description ) ]) (ModelTree.Put (\new -> ModelTree.apply put (UiId.SaveablePicture new))) a0

        UiId.SavePictureButton a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "address", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | address = x1 })) value1.address ), ( "description", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | description = x1 })) value1.description ) ]) (ModelTree.Put (\new -> ModelTree.apply put (UiId.SavePictureButton new))) a0

        UiId.PictureZoomOverlay ->
            ModelTree.noChild i

        UiId.FilePicker a0 ->
            tree_FilePicker_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.FilePicker new))) a0

        UiId.YouTube a0 ->
            tree_YouTube_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.YouTube new))) a0

        UiId.GoGame a0 ->
            tree_GoGame_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.GoGame new))) a0

        UiId.Doom a0 ->
            tree_Doom_Types_UiId (ModelTree.Put (\new -> ModelTree.apply put (UiId.Doom new))) a0

        UiId.UiSourceMapLine a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (UiId.UiSourceMapLine new))) a0

        UiId.Lazy a0 ->
            ModelTree.opaqueTree "UiId.LazyKey (not saved)" (ModelTree.Put (\new -> ModelTree.apply put (UiId.Lazy new))) a0

        UiId.AppFrame a0 ->
            tree_UiId_App (ModelTree.Put (\new -> ModelTree.apply put (UiId.AppFrame new))) a0

        UiId.AppListOverlay ->
            ModelTree.noChild i

        UiId.AppListStart a0 ->
            tree_UiId_App (ModelTree.Put (\new -> ModelTree.apply put (UiId.AppListStart new))) a0

        UiId.AppListPanel ->
            ModelTree.noChild i

        UiId.WindowCloseButton a0 ->
            tree_UiId_App (ModelTree.Put (\new -> ModelTree.apply put (UiId.WindowCloseButton new))) a0

        UiId.WindowCloseOthersButton a0 ->
            tree_UiId_App (ModelTree.Put (\new -> ModelTree.apply put (UiId.WindowCloseOthersButton new))) a0

        UiId.WindowMuteButton a0 ->
            tree_UiId_App (ModelTree.Put (\new -> ModelTree.apply put (UiId.WindowMuteButton new))) a0

        UiId.WindowVolumeSlider a0 ->
            tree_UiId_App (ModelTree.Put (\new -> ModelTree.apply put (UiId.WindowVolumeSlider new))) a0

        UiId.AppListText ->
            ModelTree.noChild i


names_UiId_UiId =
    [ "PowerOffButton"
    , "RestartButton"
    , "ConfirmPowerButton"
    , "CancelPowerButton"
    , "BrightnessDownButton"
    , "BrightnessUpButton"
    , "VolumeDownButton"
    , "VolumeUpButton"
    , "MuteButton"
    , "TestSoundButton"
    , "OlderSoundDriverButton"
    , "PictureZoomOverlay"
    , "AppListOverlay"
    , "AppListPanel"
    , "AppListText"
    ]


choose_UiId_UiId put i =
    case i of
        0 ->
            ModelTree.apply put UiId.PowerOffButton

        1 ->
            ModelTree.apply put UiId.RestartButton

        2 ->
            ModelTree.apply put UiId.ConfirmPowerButton

        3 ->
            ModelTree.apply put UiId.CancelPowerButton

        4 ->
            ModelTree.apply put UiId.BrightnessDownButton

        5 ->
            ModelTree.apply put UiId.BrightnessUpButton

        6 ->
            ModelTree.apply put UiId.VolumeDownButton

        7 ->
            ModelTree.apply put UiId.VolumeUpButton

        8 ->
            ModelTree.apply put UiId.MuteButton

        9 ->
            ModelTree.apply put UiId.TestSoundButton

        10 ->
            ModelTree.apply put UiId.OlderSoundDriverButton

        11 ->
            ModelTree.apply put UiId.PictureZoomOverlay

        12 ->
            ModelTree.apply put UiId.AppListOverlay

        13 ->
            ModelTree.apply put UiId.AppListPanel

        _ ->
            ModelTree.apply put UiId.AppListText


tree_Units_UiScale put value =
    ModelTree.quantity ModelTree.int put value


tree_VectorEditor_EditorState put value =
    ModelTree.record [ "layers", "currentLayer", "selectedNodes" ] (field_VectorEditor_EditorState put value)


field_VectorEditor_EditorState put value i =
    case i of
        0 ->
            ModelTree.list (ModelTree.tuple2 ModelTree.int tree_VectorEditor_Layer) (ModelTree.Put (\x -> ModelTree.apply put { value | layers = x })) value.layers

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | currentLayer = x })) value.currentLayer

        _ ->
            ModelTree.list tree_VectorEditor_NodeId (ModelTree.Put (\x -> ModelTree.apply put { value | selectedNodes = x })) value.selectedNodes


tree_VectorEditor_Layer put value =
    tree_VectorEditor_Shape_Layer put value


tree_VectorEditor_Model put value =
    ModelTree.record [ "camera", "zoom", "state", "undoable", "redoable", "mouse", "mouseDownAt", "panning", "placing", "ctrl", "iconSize", "panel", "saved", "deleting", "picking", "space", "channels", "pickingColor", "sliding" ] (field_VectorEditor_Model put value)


field_VectorEditor_Model put value i =
    case i of
        0 ->
            tree_VectorEditor_Fill_Point (ModelTree.Put (\x -> ModelTree.apply put { value | camera = x })) value.camera

        1 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | zoom = x })) value.zoom

        2 ->
            tree_VectorEditor_EditorState (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state

        3 ->
            ModelTree.list tree_VectorEditor_EditorState (ModelTree.Put (\x -> ModelTree.apply put { value | undoable = x })) value.undoable

        4 ->
            ModelTree.list tree_VectorEditor_EditorState (ModelTree.Put (\x -> ModelTree.apply put { value | redoable = x })) value.redoable

        5 ->
            ModelTree.maybe tree_VectorEditor_Fill_Point (ModelTree.Put (\x -> ModelTree.apply put { value | mouse = x })) value.mouse

        6 ->
            ModelTree.maybe tree_VectorEditor_Fill_Point (ModelTree.Put (\x -> ModelTree.apply put { value | mouseDownAt = x })) value.mouseDownAt

        7 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | panning = x })) value.panning

        8 ->
            ModelTree.maybe (\put1 value1 -> ModelTree.fields [ ( "index", \() -> tree_VectorEditor_NodeId (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | index = x1 })) value1.index ), ( "position", \() -> tree_VectorEditor_Fill_Point (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | position = x1 })) value1.position ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | placing = x })) value.placing

        9 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | ctrl = x })) value.ctrl

        10 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | iconSize = x })) value.iconSize

        11 ->
            tree_VectorEditor_Types_Panel (ModelTree.Put (\x -> ModelTree.apply put { value | panel = x })) value.panel

        12 ->
            ModelTree.list tree_Drawing_Saved (ModelTree.Put (\x -> ModelTree.apply put { value | saved = x })) value.saved

        13 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | deleting = x })) value.deleting

        14 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | picking = x })) value.picking

        15 ->
            tree_Paint_Types_Space (ModelTree.Put (\x -> ModelTree.apply put { value | space = x })) value.space

        16 ->
            ModelTree.tuple3 ModelTree.float ModelTree.float ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | channels = x })) value.channels

        17 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | pickingColor = x })) value.pickingColor

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | sliding = x })) value.sliding


tree_VectorEditor_NodeId put value =
    tree_VectorEditor_Shape_NodeId put value


tree_VectorEditor_Fill_Point put value =
    ModelTree.record [ "x", "y" ] (field_VectorEditor_Fill_Point put value)


field_VectorEditor_Fill_Point put value i =
    case i of
        0 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | x = x })) value.x

        _ ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | y = x })) value.y


tree_VectorEditor_Shape_Layer put value =
    ModelTree.record [ "paths", "color", "modifiers" ] (field_VectorEditor_Shape_Layer put value)


field_VectorEditor_Shape_Layer put value i =
    case i of
        0 ->
            ModelTree.list (ModelTree.list tree_VectorEditor_Shape_Node) (ModelTree.Put (\x -> ModelTree.apply put { value | paths = x })) value.paths

        1 ->
            ModelTree.opaqueTree "Color.Color" (ModelTree.Put (\x -> ModelTree.apply put { value | color = x })) value.color

        _ ->
            ModelTree.list tree_VectorEditor_Shape_Modifier (ModelTree.Put (\x -> ModelTree.apply put { value | modifiers = x })) value.modifiers


tree_VectorEditor_Shape_MirrorLine put value =
    ModelTree.record [ "point", "degrees" ] (field_VectorEditor_Shape_MirrorLine put value)


field_VectorEditor_Shape_MirrorLine put value i =
    case i of
        0 ->
            tree_VectorEditor_Fill_Point (ModelTree.Put (\x -> ModelTree.apply put { value | point = x })) value.point

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | degrees = x })) value.degrees


tree_VectorEditor_Shape_Modifier put value =
    ModelTree.record [ "enabled", "kind" ] (field_VectorEditor_Shape_Modifier put value)


field_VectorEditor_Shape_Modifier put value i =
    case i of
        0 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | enabled = x })) value.enabled

        _ ->
            tree_VectorEditor_Shape_ModifierKind (ModelTree.Put (\x -> ModelTree.apply put { value | kind = x })) value.kind


tree_VectorEditor_Shape_ModifierKind put value =
    case value of
        VectorEditor.Shape.Mirror _ ->
            ModelTree.variant "Mirror" 1 (args_VectorEditor_Shape_ModifierKind put value) [] (ModelTree.unchanged put value)

        VectorEditor.Shape.Copy _ ->
            ModelTree.variant "Copy" 1 (args_VectorEditor_Shape_ModifierKind put value) [] (ModelTree.unchanged put value)


args_VectorEditor_Shape_ModifierKind put value i =
    case value of
        VectorEditor.Shape.Mirror a0 ->
            tree_VectorEditor_Shape_MirrorLine (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Shape.Mirror new))) a0

        VectorEditor.Shape.Copy a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "copies", \() -> tree_OneOrGreater_OneOrGreater (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | copies = x1 })) value1.copies ), ( "offset", \() -> tree_VectorEditor_Fill_Point (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | offset = x1 })) value1.offset ) ]) (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Shape.Copy new))) a0


tree_VectorEditor_Shape_Node put value =
    ModelTree.record [ "position", "handlePrevious", "handleNext" ] (field_VectorEditor_Shape_Node put value)


field_VectorEditor_Shape_Node put value i =
    case i of
        0 ->
            tree_VectorEditor_Fill_Point (ModelTree.Put (\x -> ModelTree.apply put { value | position = x })) value.position

        1 ->
            tree_VectorEditor_Fill_Point (ModelTree.Put (\x -> ModelTree.apply put { value | handlePrevious = x })) value.handlePrevious

        _ ->
            tree_VectorEditor_Fill_Point (ModelTree.Put (\x -> ModelTree.apply put { value | handleNext = x })) value.handleNext


tree_VectorEditor_Shape_NodeId put value =
    ModelTree.record [ "pathIndex", "nodeIndex" ] (field_VectorEditor_Shape_NodeId put value)


field_VectorEditor_Shape_NodeId put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | pathIndex = x })) value.pathIndex

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | nodeIndex = x })) value.nodeIndex


tree_VectorEditor_Types_ModifierIndex put value =
    case value of
        VectorEditor.Types.ModifierIndex _ ->
            ModelTree.variant "ModifierIndex" 1 (args_VectorEditor_Types_ModifierIndex put value) [] (ModelTree.unchanged put value)


args_VectorEditor_Types_ModifierIndex put value i =
    case value of
        VectorEditor.Types.ModifierIndex a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.ModifierIndex new))) a0


tree_VectorEditor_Types_Panel put value =
    case value of
        VectorEditor.Types.UsagesPanel ->
            ModelTree.variant "UsagesPanel" 0 ModelTree.noChild names_VectorEditor_Types_Panel (choose_VectorEditor_Types_Panel put)

        VectorEditor.Types.PreviewPanel ->
            ModelTree.variant "PreviewPanel" 0 ModelTree.noChild names_VectorEditor_Types_Panel (choose_VectorEditor_Types_Panel put)

        VectorEditor.Types.ModifiersPanel ->
            ModelTree.variant "ModifiersPanel" 0 ModelTree.noChild names_VectorEditor_Types_Panel (choose_VectorEditor_Types_Panel put)


names_VectorEditor_Types_Panel =
    [ "UsagesPanel"
    , "PreviewPanel"
    , "ModifiersPanel"
    ]


choose_VectorEditor_Types_Panel put i =
    case i of
        0 ->
            ModelTree.apply put VectorEditor.Types.UsagesPanel

        1 ->
            ModelTree.apply put VectorEditor.Types.PreviewPanel

        _ ->
            ModelTree.apply put VectorEditor.Types.ModifiersPanel


tree_VectorEditor_Types_UiId put value =
    case value of
        VectorEditor.Types.Canvas ->
            ModelTree.variant "Canvas" 0 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.UndoButton ->
            ModelTree.variant "UndoButton" 0 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.RedoButton ->
            ModelTree.variant "RedoButton" 0 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.AddLayerButton ->
            ModelTree.variant "AddLayerButton" 0 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.DuplicateButton ->
            ModelTree.variant "DuplicateButton" 0 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.MirrorButton ->
            ModelTree.variant "MirrorButton" 0 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.LayersViewport ->
            ModelTree.variant "LayersViewport" 0 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.IconSizeButton _ ->
            ModelTree.variant "IconSizeButton" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.LayerButton _ ->
            ModelTree.variant "LayerButton" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.MoveLayerUpButton _ ->
            ModelTree.variant "MoveLayerUpButton" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.MoveLayerDownButton _ ->
            ModelTree.variant "MoveLayerDownButton" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.RemoveLayerButton _ ->
            ModelTree.variant "RemoveLayerButton" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.ColorButton _ ->
            ModelTree.variant "ColorButton" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.ColorSlider _ ->
            ModelTree.variant "ColorSlider" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.SpaceButton _ ->
            ModelTree.variant "SpaceButton" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.PickButton ->
            ModelTree.variant "PickButton" 0 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.SaveButton ->
            ModelTree.variant "SaveButton" 0 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.NameInput ->
            ModelTree.variant "NameInput" 0 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.LoadButton ->
            ModelTree.variant "LoadButton" 0 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.SavedViewport ->
            ModelTree.variant "SavedViewport" 0 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.SavedButton _ ->
            ModelTree.variant "SavedButton" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.DeleteSavedButton _ ->
            ModelTree.variant "DeleteSavedButton" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.RevertButton _ ->
            ModelTree.variant "RevertButton" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.PanelButton _ ->
            ModelTree.variant "PanelButton" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.PanelViewport _ ->
            ModelTree.variant "PanelViewport" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.UsageButton _ ->
            ModelTree.variant "UsageButton" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.AddMirrorButton ->
            ModelTree.variant "AddMirrorButton" 0 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.AddCopiesButton ->
            ModelTree.variant "AddCopiesButton" 0 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.ModifierCheckbox _ ->
            ModelTree.variant "ModifierCheckbox" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.MoveModifierUpButton _ ->
            ModelTree.variant "MoveModifierUpButton" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.MoveModifierDownButton _ ->
            ModelTree.variant "MoveModifierDownButton" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.RemoveModifierButton _ ->
            ModelTree.variant "RemoveModifierButton" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.MirrorAngleSlider _ ->
            ModelTree.variant "MirrorAngleSlider" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.FewerCopiesButton _ ->
            ModelTree.variant "FewerCopiesButton" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)

        VectorEditor.Types.MoreCopiesButton _ ->
            ModelTree.variant "MoreCopiesButton" 1 (args_VectorEditor_Types_UiId put value) names_VectorEditor_Types_UiId (choose_VectorEditor_Types_UiId put)


args_VectorEditor_Types_UiId put value i =
    case value of
        VectorEditor.Types.Canvas ->
            ModelTree.noChild i

        VectorEditor.Types.UndoButton ->
            ModelTree.noChild i

        VectorEditor.Types.RedoButton ->
            ModelTree.noChild i

        VectorEditor.Types.AddLayerButton ->
            ModelTree.noChild i

        VectorEditor.Types.DuplicateButton ->
            ModelTree.noChild i

        VectorEditor.Types.MirrorButton ->
            ModelTree.noChild i

        VectorEditor.Types.LayersViewport ->
            ModelTree.noChild i

        VectorEditor.Types.IconSizeButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.IconSizeButton new))) a0

        VectorEditor.Types.LayerButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.LayerButton new))) a0

        VectorEditor.Types.MoveLayerUpButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.MoveLayerUpButton new))) a0

        VectorEditor.Types.MoveLayerDownButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.MoveLayerDownButton new))) a0

        VectorEditor.Types.RemoveLayerButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.RemoveLayerButton new))) a0

        VectorEditor.Types.ColorButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.ColorButton new))) a0

        VectorEditor.Types.ColorSlider a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.ColorSlider new))) a0

        VectorEditor.Types.SpaceButton a0 ->
            tree_Paint_Types_Space (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.SpaceButton new))) a0

        VectorEditor.Types.PickButton ->
            ModelTree.noChild i

        VectorEditor.Types.SaveButton ->
            ModelTree.noChild i

        VectorEditor.Types.NameInput ->
            ModelTree.noChild i

        VectorEditor.Types.LoadButton ->
            ModelTree.noChild i

        VectorEditor.Types.SavedViewport ->
            ModelTree.noChild i

        VectorEditor.Types.SavedButton a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.SavedButton new))) a0

        VectorEditor.Types.DeleteSavedButton a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.DeleteSavedButton new))) a0

        VectorEditor.Types.RevertButton a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.RevertButton new))) a0

        VectorEditor.Types.PanelButton a0 ->
            tree_VectorEditor_Types_Panel (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.PanelButton new))) a0

        VectorEditor.Types.PanelViewport a0 ->
            tree_VectorEditor_Types_Panel (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.PanelViewport new))) a0

        VectorEditor.Types.UsageButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.UsageButton new))) a0

        VectorEditor.Types.AddMirrorButton ->
            ModelTree.noChild i

        VectorEditor.Types.AddCopiesButton ->
            ModelTree.noChild i

        VectorEditor.Types.ModifierCheckbox a0 ->
            tree_VectorEditor_Types_ModifierIndex (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.ModifierCheckbox new))) a0

        VectorEditor.Types.MoveModifierUpButton a0 ->
            tree_VectorEditor_Types_ModifierIndex (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.MoveModifierUpButton new))) a0

        VectorEditor.Types.MoveModifierDownButton a0 ->
            tree_VectorEditor_Types_ModifierIndex (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.MoveModifierDownButton new))) a0

        VectorEditor.Types.RemoveModifierButton a0 ->
            tree_VectorEditor_Types_ModifierIndex (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.RemoveModifierButton new))) a0

        VectorEditor.Types.MirrorAngleSlider a0 ->
            tree_VectorEditor_Types_ModifierIndex (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.MirrorAngleSlider new))) a0

        VectorEditor.Types.FewerCopiesButton a0 ->
            tree_VectorEditor_Types_ModifierIndex (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.FewerCopiesButton new))) a0

        VectorEditor.Types.MoreCopiesButton a0 ->
            tree_VectorEditor_Types_ModifierIndex (ModelTree.Put (\new -> ModelTree.apply put (VectorEditor.Types.MoreCopiesButton new))) a0


names_VectorEditor_Types_UiId =
    [ "Canvas"
    , "UndoButton"
    , "RedoButton"
    , "AddLayerButton"
    , "DuplicateButton"
    , "MirrorButton"
    , "LayersViewport"
    , "PickButton"
    , "SaveButton"
    , "NameInput"
    , "LoadButton"
    , "SavedViewport"
    , "AddMirrorButton"
    , "AddCopiesButton"
    ]


choose_VectorEditor_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put VectorEditor.Types.Canvas

        1 ->
            ModelTree.apply put VectorEditor.Types.UndoButton

        2 ->
            ModelTree.apply put VectorEditor.Types.RedoButton

        3 ->
            ModelTree.apply put VectorEditor.Types.AddLayerButton

        4 ->
            ModelTree.apply put VectorEditor.Types.DuplicateButton

        5 ->
            ModelTree.apply put VectorEditor.Types.MirrorButton

        6 ->
            ModelTree.apply put VectorEditor.Types.LayersViewport

        7 ->
            ModelTree.apply put VectorEditor.Types.PickButton

        8 ->
            ModelTree.apply put VectorEditor.Types.SaveButton

        9 ->
            ModelTree.apply put VectorEditor.Types.NameInput

        10 ->
            ModelTree.apply put VectorEditor.Types.LoadButton

        11 ->
            ModelTree.apply put VectorEditor.Types.SavedViewport

        12 ->
            ModelTree.apply put VectorEditor.Types.AddMirrorButton

        _ ->
            ModelTree.apply put VectorEditor.Types.AddCopiesButton


tree_Weather_Day put value =
    ModelTree.record [ "date", "code", "high", "low" ] (field_Weather_Day put value)


field_Weather_Day put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | date = x })) value.date

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | code = x })) value.code

        2 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | high = x })) value.high

        _ ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | low = x })) value.low


tree_Weather_Forecast put value =
    ModelTree.record [ "temperature", "humidity", "wind", "code", "time", "days", "utcOffsetSeconds", "timeZone" ] (field_Weather_Forecast put value)


field_Weather_Forecast put value i =
    case i of
        0 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | temperature = x })) value.temperature

        1 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | humidity = x })) value.humidity

        2 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | wind = x })) value.wind

        3 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | code = x })) value.code

        4 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | time = x })) value.time

        5 ->
            ModelTree.list tree_Weather_Day (ModelTree.Put (\x -> ModelTree.apply put { value | days = x })) value.days

        6 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | utcOffsetSeconds = x })) value.utcOffsetSeconds

        _ ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | timeZone = x })) value.timeZone


tree_Weather_Place put value =
    ModelTree.record [ "latitude", "longitude", "name" ] (field_Weather_Place put value)


field_Weather_Place put value i =
    case i of
        0 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | latitude = x })) value.latitude

        1 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | longitude = x })) value.longitude

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name


tree_Weather_WeatherState put value =
    case value of
        Weather.NoWeather ->
            ModelTree.variant "NoWeather" 0 (args_Weather_WeatherState put value) names_Weather_WeatherState (choose_Weather_WeatherState put)

        Weather.FindingPlace ->
            ModelTree.variant "FindingPlace" 0 (args_Weather_WeatherState put value) names_Weather_WeatherState (choose_Weather_WeatherState put)

        Weather.LoadingForecast _ ->
            ModelTree.variant "LoadingForecast" 1 (args_Weather_WeatherState put value) names_Weather_WeatherState (choose_Weather_WeatherState put)

        Weather.GotWeather _ _ ->
            ModelTree.variant "GotWeather" 2 (args_Weather_WeatherState put value) names_Weather_WeatherState (choose_Weather_WeatherState put)

        Weather.WeatherFailed _ ->
            ModelTree.variant "WeatherFailed" 1 (args_Weather_WeatherState put value) names_Weather_WeatherState (choose_Weather_WeatherState put)


args_Weather_WeatherState put value i =
    case value of
        Weather.NoWeather ->
            ModelTree.noChild i

        Weather.FindingPlace ->
            ModelTree.noChild i

        Weather.LoadingForecast a0 ->
            tree_Weather_Place (ModelTree.Put (\new -> ModelTree.apply put (Weather.LoadingForecast new))) a0

        Weather.GotWeather a0 a1 ->
            case i of
                0 ->
                    tree_Weather_Place (ModelTree.Put (\new -> ModelTree.apply put (Weather.GotWeather new a1))) a0

                _ ->
                    tree_Weather_Forecast (ModelTree.Put (\new -> ModelTree.apply put (Weather.GotWeather a0 new))) a1

        Weather.WeatherFailed a0 ->
            tree_Effect_HttpError (ModelTree.Put (\new -> ModelTree.apply put (Weather.WeatherFailed new))) a0


names_Weather_WeatherState =
    [ "NoWeather"
    , "FindingPlace"
    ]


choose_Weather_WeatherState put i =
    case i of
        0 ->
            ModelTree.apply put Weather.NoWeather

        _ ->
            ModelTree.apply put Weather.FindingPlace


tree_Weather_Types_UiId put value =
    case value of
        Weather.Types.RefreshButton ->
            ModelTree.variant "RefreshButton" 0 ModelTree.noChild names_Weather_Types_UiId (choose_Weather_Types_UiId put)


names_Weather_Types_UiId =
    [ "RefreshButton"
    ]


choose_Weather_Types_UiId put _ =
    ModelTree.apply put Weather.Types.RefreshButton


tree_WebViewer_ImageState put value =
    case value of
        WebViewer.ImageLoading ->
            ModelTree.variant "ImageLoading" 0 (args_WebViewer_ImageState put value) names_WebViewer_ImageState (choose_WebViewer_ImageState put)

        WebViewer.ImageLoaded _ ->
            ModelTree.variant "ImageLoaded" 1 (args_WebViewer_ImageState put value) names_WebViewer_ImageState (choose_WebViewer_ImageState put)

        WebViewer.ImageFailed _ ->
            ModelTree.variant "ImageFailed" 1 (args_WebViewer_ImageState put value) names_WebViewer_ImageState (choose_WebViewer_ImageState put)


args_WebViewer_ImageState put value i =
    case value of
        WebViewer.ImageLoading ->
            ModelTree.noChild i

        WebViewer.ImageLoaded a0 ->
            tree_WebViewer_Picture_Stored (ModelTree.Put (\new -> ModelTree.apply put (WebViewer.ImageLoaded new))) a0

        WebViewer.ImageFailed a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (WebViewer.ImageFailed new))) a0


names_WebViewer_ImageState =
    [ "ImageLoading"
    ]


choose_WebViewer_ImageState put _ =
    ModelTree.apply put WebViewer.ImageLoading


tree_WebViewer_Mode put value =
    case value of
        WebViewer.ArticleMode ->
            ModelTree.variant "ArticleMode" 0 ModelTree.noChild names_WebViewer_Mode (choose_WebViewer_Mode put)

        WebViewer.TextMode ->
            ModelTree.variant "TextMode" 0 ModelTree.noChild names_WebViewer_Mode (choose_WebViewer_Mode put)

        WebViewer.HtmlMode ->
            ModelTree.variant "HtmlMode" 0 ModelTree.noChild names_WebViewer_Mode (choose_WebViewer_Mode put)


names_WebViewer_Mode =
    [ "ArticleMode"
    , "TextMode"
    , "HtmlMode"
    ]


choose_WebViewer_Mode put i =
    case i of
        0 ->
            ModelTree.apply put WebViewer.ArticleMode

        1 ->
            ModelTree.apply put WebViewer.TextMode

        _ ->
            ModelTree.apply put WebViewer.HtmlMode


tree_WebViewer_Model put value =
    ModelTree.record [ "mode", "page", "number", "back", "forward", "requestCount" ] (field_WebViewer_Model put value)


field_WebViewer_Model put value i =
    case i of
        0 ->
            tree_WebViewer_Mode (ModelTree.Put (\x -> ModelTree.apply put { value | mode = x })) value.mode

        1 ->
            tree_WebViewer_Page (ModelTree.Put (\x -> ModelTree.apply put { value | page = x })) value.page

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        3 ->
            ModelTree.list tree_WebViewer_Visit (ModelTree.Put (\x -> ModelTree.apply put { value | back = x })) value.back

        4 ->
            ModelTree.list tree_WebViewer_Visit (ModelTree.Put (\x -> ModelTree.apply put { value | forward = x })) value.forward

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | requestCount = x })) value.requestCount


tree_WebViewer_Page put value =
    case value of
        WebViewer.NoPage ->
            ModelTree.variant "NoPage" 0 (args_WebViewer_Page put value) names_WebViewer_Page (choose_WebViewer_Page put)

        WebViewer.Loading _ ->
            ModelTree.variant "Loading" 1 (args_WebViewer_Page put value) names_WebViewer_Page (choose_WebViewer_Page put)

        WebViewer.Loaded _ ->
            ModelTree.variant "Loaded" 1 (args_WebViewer_Page put value) names_WebViewer_Page (choose_WebViewer_Page put)

        WebViewer.SoundPage _ ->
            ModelTree.variant "SoundPage" 1 (args_WebViewer_Page put value) names_WebViewer_Page (choose_WebViewer_Page put)

        WebViewer.Failed _ ->
            ModelTree.variant "Failed" 1 (args_WebViewer_Page put value) names_WebViewer_Page (choose_WebViewer_Page put)

        WebViewer.Forgotten _ ->
            ModelTree.variant "Forgotten" 1 (args_WebViewer_Page put value) names_WebViewer_Page (choose_WebViewer_Page put)


args_WebViewer_Page put value i =
    case value of
        WebViewer.NoPage ->
            ModelTree.noChild i

        WebViewer.Loading a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (WebViewer.Loading new))) a0

        WebViewer.Loaded a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "url", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | url = x1 })) value1.url ), ( "status", \() -> ModelTree.int (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | status = x1 })) value1.status ), ( "html", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | html = x1 })) value1.html ), ( "blocks", \() -> ModelTree.list tree_WebViewer_Types_Block (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | blocks = x1 })) value1.blocks ), ( "article", \() -> ModelTree.maybe (\put2 value2 -> ModelTree.fields [ ( "first", \() -> ModelTree.int (ModelTree.Put (\x2 -> ModelTree.apply put2 { value2 | first = x2 })) value2.first ), ( "count", \() -> ModelTree.int (ModelTree.Put (\x2 -> ModelTree.apply put2 { value2 | count = x2 })) value2.count ) ]) (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | article = x1 })) value1.article ), ( "images", \() -> ModelTree.array tree_WebViewer_PageImage (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | images = x1 })) value1.images ) ]) (ModelTree.Put (\new -> ModelTree.apply put (WebViewer.Loaded new))) a0

        WebViewer.SoundPage a0 ->
            tree_WebViewer_Sound (ModelTree.Put (\new -> ModelTree.apply put (WebViewer.SoundPage new))) a0

        WebViewer.Failed a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "url", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | url = x1 })) value1.url ), ( "error", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | error = x1 })) value1.error ) ]) (ModelTree.Put (\new -> ModelTree.apply put (WebViewer.Failed new))) a0

        WebViewer.Forgotten a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (WebViewer.Forgotten new))) a0


names_WebViewer_Page =
    [ "NoPage"
    ]


choose_WebViewer_Page put _ =
    ModelTree.apply put WebViewer.NoPage


tree_WebViewer_PageImage put value =
    ModelTree.record [ "url", "alt", "state" ] (field_WebViewer_PageImage put value)


field_WebViewer_PageImage put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | url = x })) value.url

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | alt = x })) value.alt

        _ ->
            tree_WebViewer_ImageState (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state


tree_WebViewer_Sound put value =
    ModelTree.record [ "url", "file", "position", "playingSince" ] (field_WebViewer_Sound put value)


field_WebViewer_Sound put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | url = x })) value.url

        1 ->
            ModelTree.opaqueTree "AudioFile.AudioFile" (ModelTree.Put (\x -> ModelTree.apply put { value | file = x })) value.file

        2 ->
            ModelTree.quantity ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | position = x })) value.position

        _ ->
            ModelTree.maybe ModelTree.posix (ModelTree.Put (\x -> ModelTree.apply put { value | playingSince = x })) value.playingSince


tree_WebViewer_Visit put value =
    ModelTree.record [ "number", "page" ] (field_WebViewer_Visit put value)


field_WebViewer_Visit put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        _ ->
            tree_WebViewer_Page (ModelTree.Put (\x -> ModelTree.apply put { value | page = x })) value.page


tree_WebViewer_Picture_Picture put value =
    ModelTree.record [ "width", "height", "image" ] (field_WebViewer_Picture_Picture put value)


field_WebViewer_Picture_Picture put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | width = x })) value.width

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | height = x })) value.height

        _ ->
            tree_Image_Image (ModelTree.Put (\x -> ModelTree.apply put { value | image = x })) value.image


tree_WebViewer_Picture_Stored put value =
    ModelTree.record [ "width", "height", "picture" ] (field_WebViewer_Picture_Stored put value)


field_WebViewer_Picture_Stored put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | width = x })) value.width

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | height = x })) value.height

        _ ->
            ModelTree.largeData tree_WebViewer_Picture_Picture (ModelTree.Put (\x -> ModelTree.apply put { value | picture = x })) value.picture


tree_WebViewer_Types_Block put value =
    case value of
        WebViewer.Types.TextBlock _ ->
            ModelTree.variant "TextBlock" 1 (args_WebViewer_Types_Block put value) [] (ModelTree.unchanged put value)

        WebViewer.Types.ImageBlock _ ->
            ModelTree.variant "ImageBlock" 1 (args_WebViewer_Types_Block put value) [] (ModelTree.unchanged put value)


args_WebViewer_Types_Block put value i =
    case value of
        WebViewer.Types.TextBlock a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "kind", \() -> tree_WebViewer_Types_Kind (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | kind = x1 })) value1.kind ), ( "spaceBefore", \() -> ModelTree.bool (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | spaceBefore = x1 })) value1.spaceBefore ), ( "spans", \() -> ModelTree.list tree_WebViewer_Types_Span (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | spans = x1 })) value1.spans ) ]) (ModelTree.Put (\new -> ModelTree.apply put (WebViewer.Types.TextBlock new))) a0

        WebViewer.Types.ImageBlock a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (WebViewer.Types.ImageBlock new))) a0


tree_WebViewer_Types_Kind put value =
    case value of
        WebViewer.Types.Paragraph ->
            ModelTree.variant "Paragraph" 0 ModelTree.noChild names_WebViewer_Types_Kind (choose_WebViewer_Types_Kind put)

        WebViewer.Types.BigHeading ->
            ModelTree.variant "BigHeading" 0 ModelTree.noChild names_WebViewer_Types_Kind (choose_WebViewer_Types_Kind put)

        WebViewer.Types.Heading ->
            ModelTree.variant "Heading" 0 ModelTree.noChild names_WebViewer_Types_Kind (choose_WebViewer_Types_Kind put)

        WebViewer.Types.Preformatted ->
            ModelTree.variant "Preformatted" 0 ModelTree.noChild names_WebViewer_Types_Kind (choose_WebViewer_Types_Kind put)


names_WebViewer_Types_Kind =
    [ "Paragraph"
    , "BigHeading"
    , "Heading"
    , "Preformatted"
    ]


choose_WebViewer_Types_Kind put i =
    case i of
        0 ->
            ModelTree.apply put WebViewer.Types.Paragraph

        1 ->
            ModelTree.apply put WebViewer.Types.BigHeading

        2 ->
            ModelTree.apply put WebViewer.Types.Heading

        _ ->
            ModelTree.apply put WebViewer.Types.Preformatted


tree_WebViewer_Types_Span put value =
    ModelTree.record [ "text", "style", "link" ] (field_WebViewer_Types_Span put value)


field_WebViewer_Types_Span put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text

        1 ->
            tree_WebViewer_Types_Style (ModelTree.Put (\x -> ModelTree.apply put { value | style = x })) value.style

        _ ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | link = x })) value.link


tree_WebViewer_Types_Style put value =
    case value of
        WebViewer.Types.Plain ->
            ModelTree.variant "Plain" 0 ModelTree.noChild names_WebViewer_Types_Style (choose_WebViewer_Types_Style put)

        WebViewer.Types.Bold ->
            ModelTree.variant "Bold" 0 ModelTree.noChild names_WebViewer_Types_Style (choose_WebViewer_Types_Style put)

        WebViewer.Types.Italic ->
            ModelTree.variant "Italic" 0 ModelTree.noChild names_WebViewer_Types_Style (choose_WebViewer_Types_Style put)

        WebViewer.Types.BoldItalic ->
            ModelTree.variant "BoldItalic" 0 ModelTree.noChild names_WebViewer_Types_Style (choose_WebViewer_Types_Style put)

        WebViewer.Types.Code ->
            ModelTree.variant "Code" 0 ModelTree.noChild names_WebViewer_Types_Style (choose_WebViewer_Types_Style put)


names_WebViewer_Types_Style =
    [ "Plain"
    , "Bold"
    , "Italic"
    , "BoldItalic"
    , "Code"
    ]


choose_WebViewer_Types_Style put i =
    case i of
        0 ->
            ModelTree.apply put WebViewer.Types.Plain

        1 ->
            ModelTree.apply put WebViewer.Types.Bold

        2 ->
            ModelTree.apply put WebViewer.Types.Italic

        3 ->
            ModelTree.apply put WebViewer.Types.BoldItalic

        _ ->
            ModelTree.apply put WebViewer.Types.Code


tree_WebViewer_Types_UiId put value =
    case value of
        WebViewer.Types.UrlInput ->
            ModelTree.variant "UrlInput" 0 (args_WebViewer_Types_UiId put value) names_WebViewer_Types_UiId (choose_WebViewer_Types_UiId put)

        WebViewer.Types.GoButton ->
            ModelTree.variant "GoButton" 0 (args_WebViewer_Types_UiId put value) names_WebViewer_Types_UiId (choose_WebViewer_Types_UiId put)

        WebViewer.Types.BackButton ->
            ModelTree.variant "BackButton" 0 (args_WebViewer_Types_UiId put value) names_WebViewer_Types_UiId (choose_WebViewer_Types_UiId put)

        WebViewer.Types.ForwardButton ->
            ModelTree.variant "ForwardButton" 0 (args_WebViewer_Types_UiId put value) names_WebViewer_Types_UiId (choose_WebViewer_Types_UiId put)

        WebViewer.Types.ReloadButton ->
            ModelTree.variant "ReloadButton" 0 (args_WebViewer_Types_UiId put value) names_WebViewer_Types_UiId (choose_WebViewer_Types_UiId put)

        WebViewer.Types.ArticleModeButton ->
            ModelTree.variant "ArticleModeButton" 0 (args_WebViewer_Types_UiId put value) names_WebViewer_Types_UiId (choose_WebViewer_Types_UiId put)

        WebViewer.Types.TextModeButton ->
            ModelTree.variant "TextModeButton" 0 (args_WebViewer_Types_UiId put value) names_WebViewer_Types_UiId (choose_WebViewer_Types_UiId put)

        WebViewer.Types.HtmlModeButton ->
            ModelTree.variant "HtmlModeButton" 0 (args_WebViewer_Types_UiId put value) names_WebViewer_Types_UiId (choose_WebViewer_Types_UiId put)

        WebViewer.Types.PlayButton ->
            ModelTree.variant "PlayButton" 0 (args_WebViewer_Types_UiId put value) names_WebViewer_Types_UiId (choose_WebViewer_Types_UiId put)

        WebViewer.Types.SeekBar ->
            ModelTree.variant "SeekBar" 0 (args_WebViewer_Types_UiId put value) names_WebViewer_Types_UiId (choose_WebViewer_Types_UiId put)

        WebViewer.Types.TextViewport _ ->
            ModelTree.variant "TextViewport" 1 (args_WebViewer_Types_UiId put value) names_WebViewer_Types_UiId (choose_WebViewer_Types_UiId put)

        WebViewer.Types.HtmlViewport _ ->
            ModelTree.variant "HtmlViewport" 1 (args_WebViewer_Types_UiId put value) names_WebViewer_Types_UiId (choose_WebViewer_Types_UiId put)

        WebViewer.Types.PageLink ->
            ModelTree.variant "PageLink" 0 (args_WebViewer_Types_UiId put value) names_WebViewer_Types_UiId (choose_WebViewer_Types_UiId put)


args_WebViewer_Types_UiId put value i =
    case value of
        WebViewer.Types.UrlInput ->
            ModelTree.noChild i

        WebViewer.Types.GoButton ->
            ModelTree.noChild i

        WebViewer.Types.BackButton ->
            ModelTree.noChild i

        WebViewer.Types.ForwardButton ->
            ModelTree.noChild i

        WebViewer.Types.ReloadButton ->
            ModelTree.noChild i

        WebViewer.Types.ArticleModeButton ->
            ModelTree.noChild i

        WebViewer.Types.TextModeButton ->
            ModelTree.noChild i

        WebViewer.Types.HtmlModeButton ->
            ModelTree.noChild i

        WebViewer.Types.PlayButton ->
            ModelTree.noChild i

        WebViewer.Types.SeekBar ->
            ModelTree.noChild i

        WebViewer.Types.TextViewport a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (WebViewer.Types.TextViewport new))) a0

        WebViewer.Types.HtmlViewport a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (WebViewer.Types.HtmlViewport new))) a0

        WebViewer.Types.PageLink ->
            ModelTree.noChild i


names_WebViewer_Types_UiId =
    [ "UrlInput"
    , "GoButton"
    , "BackButton"
    , "ForwardButton"
    , "ReloadButton"
    , "ArticleModeButton"
    , "TextModeButton"
    , "HtmlModeButton"
    , "PlayButton"
    , "SeekBar"
    , "PageLink"
    ]


choose_WebViewer_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put WebViewer.Types.UrlInput

        1 ->
            ModelTree.apply put WebViewer.Types.GoButton

        2 ->
            ModelTree.apply put WebViewer.Types.BackButton

        3 ->
            ModelTree.apply put WebViewer.Types.ForwardButton

        4 ->
            ModelTree.apply put WebViewer.Types.ReloadButton

        5 ->
            ModelTree.apply put WebViewer.Types.ArticleModeButton

        6 ->
            ModelTree.apply put WebViewer.Types.TextModeButton

        7 ->
            ModelTree.apply put WebViewer.Types.HtmlModeButton

        8 ->
            ModelTree.apply put WebViewer.Types.PlayButton

        9 ->
            ModelTree.apply put WebViewer.Types.SeekBar

        _ ->
            ModelTree.apply put WebViewer.Types.PageLink


tree_Wikipedia_Address put value =
    case value of
        Wikipedia.Home ->
            ModelTree.variant "Home" 0 (args_Wikipedia_Address put value) names_Wikipedia_Address (choose_Wikipedia_Address put)

        Wikipedia.SearchFor _ ->
            ModelTree.variant "SearchFor" 1 (args_Wikipedia_Address put value) names_Wikipedia_Address (choose_Wikipedia_Address put)

        Wikipedia.ArticleAt _ ->
            ModelTree.variant "ArticleAt" 1 (args_Wikipedia_Address put value) names_Wikipedia_Address (choose_Wikipedia_Address put)

        Wikipedia.RandomArticle ->
            ModelTree.variant "RandomArticle" 0 (args_Wikipedia_Address put value) names_Wikipedia_Address (choose_Wikipedia_Address put)


args_Wikipedia_Address put value i =
    case value of
        Wikipedia.Home ->
            ModelTree.noChild i

        Wikipedia.SearchFor a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Wikipedia.SearchFor new))) a0

        Wikipedia.ArticleAt a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Wikipedia.ArticleAt new))) a0

        Wikipedia.RandomArticle ->
            ModelTree.noChild i


names_Wikipedia_Address =
    [ "Home"
    , "RandomArticle"
    ]


choose_Wikipedia_Address put i =
    case i of
        0 ->
            ModelTree.apply put Wikipedia.Home

        _ ->
            ModelTree.apply put Wikipedia.RandomArticle


tree_Wikipedia_Model put value =
    ModelTree.record [ "page", "back", "forward", "requestCount" ] (field_Wikipedia_Model put value)


field_Wikipedia_Model put value i =
    case i of
        0 ->
            tree_Wikipedia_Page (ModelTree.Put (\x -> ModelTree.apply put { value | page = x })) value.page

        1 ->
            ModelTree.list tree_Wikipedia_Page (ModelTree.Put (\x -> ModelTree.apply put { value | back = x })) value.back

        2 ->
            ModelTree.list tree_Wikipedia_Page (ModelTree.Put (\x -> ModelTree.apply put { value | forward = x })) value.forward

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | requestCount = x })) value.requestCount


tree_Wikipedia_Page put value =
    ModelTree.record [ "number", "address", "state" ] (field_Wikipedia_Page put value)


field_Wikipedia_Page put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        1 ->
            tree_Wikipedia_Address (ModelTree.Put (\x -> ModelTree.apply put { value | address = x })) value.address

        _ ->
            tree_Wikipedia_PageState (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state


tree_Wikipedia_PageState put value =
    case value of
        Wikipedia.Loading ->
            ModelTree.variant "Loading" 0 (args_Wikipedia_PageState put value) names_Wikipedia_PageState (choose_Wikipedia_PageState put)

        Wikipedia.Results _ ->
            ModelTree.variant "Results" 1 (args_Wikipedia_PageState put value) names_Wikipedia_PageState (choose_Wikipedia_PageState put)

        Wikipedia.Article _ ->
            ModelTree.variant "Article" 1 (args_Wikipedia_PageState put value) names_Wikipedia_PageState (choose_Wikipedia_PageState put)

        Wikipedia.Failed _ ->
            ModelTree.variant "Failed" 1 (args_Wikipedia_PageState put value) names_Wikipedia_PageState (choose_Wikipedia_PageState put)

        Wikipedia.Forgotten ->
            ModelTree.variant "Forgotten" 0 (args_Wikipedia_PageState put value) names_Wikipedia_PageState (choose_Wikipedia_PageState put)


args_Wikipedia_PageState put value i =
    case value of
        Wikipedia.Loading ->
            ModelTree.noChild i

        Wikipedia.Results a0 ->
            ModelTree.list tree_Wikipedia_Api_SearchResult (ModelTree.Put (\new -> ModelTree.apply put (Wikipedia.Results new))) a0

        Wikipedia.Article a0 ->
            (\put1 value1 -> ModelTree.fields [ ( "title", \() -> ModelTree.string (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | title = x1 })) value1.title ), ( "blocks", \() -> ModelTree.list tree_WebViewer_Types_Block (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | blocks = x1 })) value1.blocks ), ( "images", \() -> ModelTree.array tree_WebViewer_PageImage (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | images = x1 })) value1.images ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Wikipedia.Article new))) a0

        Wikipedia.Failed a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (Wikipedia.Failed new))) a0

        Wikipedia.Forgotten ->
            ModelTree.noChild i


names_Wikipedia_PageState =
    [ "Loading"
    , "Forgotten"
    ]


choose_Wikipedia_PageState put i =
    case i of
        0 ->
            ModelTree.apply put Wikipedia.Loading

        _ ->
            ModelTree.apply put Wikipedia.Forgotten


tree_Wikipedia_Api_SearchResult put value =
    ModelTree.record [ "title", "description" ] (field_Wikipedia_Api_SearchResult put value)


field_Wikipedia_Api_SearchResult put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | description = x })) value.description


tree_Wikipedia_Types_UiId put value =
    case value of
        Wikipedia.Types.SearchInput ->
            ModelTree.variant "SearchInput" 0 (args_Wikipedia_Types_UiId put value) names_Wikipedia_Types_UiId (choose_Wikipedia_Types_UiId put)

        Wikipedia.Types.SearchButton ->
            ModelTree.variant "SearchButton" 0 (args_Wikipedia_Types_UiId put value) names_Wikipedia_Types_UiId (choose_Wikipedia_Types_UiId put)

        Wikipedia.Types.BackButton ->
            ModelTree.variant "BackButton" 0 (args_Wikipedia_Types_UiId put value) names_Wikipedia_Types_UiId (choose_Wikipedia_Types_UiId put)

        Wikipedia.Types.ForwardButton ->
            ModelTree.variant "ForwardButton" 0 (args_Wikipedia_Types_UiId put value) names_Wikipedia_Types_UiId (choose_Wikipedia_Types_UiId put)

        Wikipedia.Types.RandomButton ->
            ModelTree.variant "RandomButton" 0 (args_Wikipedia_Types_UiId put value) names_Wikipedia_Types_UiId (choose_Wikipedia_Types_UiId put)

        Wikipedia.Types.ResultButton _ ->
            ModelTree.variant "ResultButton" 1 (args_Wikipedia_Types_UiId put value) names_Wikipedia_Types_UiId (choose_Wikipedia_Types_UiId put)

        Wikipedia.Types.Link ->
            ModelTree.variant "Link" 0 (args_Wikipedia_Types_UiId put value) names_Wikipedia_Types_UiId (choose_Wikipedia_Types_UiId put)

        Wikipedia.Types.PageViewport _ ->
            ModelTree.variant "PageViewport" 1 (args_Wikipedia_Types_UiId put value) names_Wikipedia_Types_UiId (choose_Wikipedia_Types_UiId put)


args_Wikipedia_Types_UiId put value i =
    case value of
        Wikipedia.Types.SearchInput ->
            ModelTree.noChild i

        Wikipedia.Types.SearchButton ->
            ModelTree.noChild i

        Wikipedia.Types.BackButton ->
            ModelTree.noChild i

        Wikipedia.Types.ForwardButton ->
            ModelTree.noChild i

        Wikipedia.Types.RandomButton ->
            ModelTree.noChild i

        Wikipedia.Types.ResultButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Wikipedia.Types.ResultButton new))) a0

        Wikipedia.Types.Link ->
            ModelTree.noChild i

        Wikipedia.Types.PageViewport a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Wikipedia.Types.PageViewport new))) a0


names_Wikipedia_Types_UiId =
    [ "SearchInput"
    , "SearchButton"
    , "BackButton"
    , "ForwardButton"
    , "RandomButton"
    , "Link"
    ]


choose_Wikipedia_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put Wikipedia.Types.SearchInput

        1 ->
            ModelTree.apply put Wikipedia.Types.SearchButton

        2 ->
            ModelTree.apply put Wikipedia.Types.BackButton

        3 ->
            ModelTree.apply put Wikipedia.Types.ForwardButton

        4 ->
            ModelTree.apply put Wikipedia.Types.RandomButton

        _ ->
            ModelTree.apply put Wikipedia.Types.Link


tree_Workers_Job put value =
    case value of
        Workers.SelfTest _ ->
            ModelTree.variant "SelfTest" 1 (args_Workers_Job put value) [] (ModelTree.unchanged put value)

        Workers.TypeCheck _ ->
            ModelTree.variant "TypeCheck" 1 (args_Workers_Job put value) [] (ModelTree.unchanged put value)

        Workers.TypeCheckDeclarations _ ->
            ModelTree.variant "TypeCheckDeclarations" 1 (args_Workers_Job put value) [] (ModelTree.unchanged put value)

        Workers.TypeCheckRules _ ->
            ModelTree.variant "TypeCheckRules" 1 (args_Workers_Job put value) [] (ModelTree.unchanged put value)

        Workers.DecodePicture _ _ ->
            ModelTree.variant "DecodePicture" 2 (args_Workers_Job put value) [] (ModelTree.unchanged put value)

        Workers.StudyPicture _ ->
            ModelTree.variant "StudyPicture" 1 (args_Workers_Job put value) [] (ModelTree.unchanged put value)

        Workers.SyncthingList _ ->
            ModelTree.variant "SyncthingList" 1 (args_Workers_Job put value) [] (ModelTree.unchanged put value)

        Workers.SyncthingRead _ _ ->
            ModelTree.variant "SyncthingRead" 2 (args_Workers_Job put value) [] (ModelTree.unchanged put value)

        Workers.UnlockPicture _ _ _ ->
            ModelTree.variant "UnlockPicture" 3 (args_Workers_Job put value) [] (ModelTree.unchanged put value)

        Workers.ShieldFile _ _ ->
            ModelTree.variant "ShieldFile" 2 (args_Workers_Job put value) [] (ModelTree.unchanged put value)

        Workers.WorkOutChessMove _ ->
            ModelTree.variant "WorkOutChessMove" 1 (args_Workers_Job put value) [] (ModelTree.unchanged put value)

        Workers.WorkOutGoMove _ ->
            ModelTree.variant "WorkOutGoMove" 1 (args_Workers_Job put value) [] (ModelTree.unchanged put value)

        Workers.UnpackWad _ ->
            ModelTree.variant "UnpackWad" 1 (args_Workers_Job put value) [] (ModelTree.unchanged put value)


args_Workers_Job put value i =
    case value of
        Workers.SelfTest a0 ->
            ModelTree.list ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Workers.SelfTest new))) a0

        Workers.TypeCheck a0 ->
            tree_TypeCheck_Run_Job (ModelTree.Put (\new -> ModelTree.apply put (Workers.TypeCheck new))) a0

        Workers.TypeCheckDeclarations a0 ->
            tree_TypeCheck_Run_DeclarationsJob (ModelTree.Put (\new -> ModelTree.apply put (Workers.TypeCheckDeclarations new))) a0

        Workers.TypeCheckRules a0 ->
            tree_TypeCheck_Run_RulesJob (ModelTree.Put (\new -> ModelTree.apply put (Workers.TypeCheckRules new))) a0

        Workers.DecodePicture a0 a1 ->
            case i of
                0 ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Workers.DecodePicture new a1))) a0

                _ ->
                    ModelTree.largeData ModelTree.bytes (ModelTree.Put (\new -> ModelTree.apply put (Workers.DecodePicture a0 new))) a1

        Workers.StudyPicture a0 ->
            ModelTree.largeData ModelTree.bytes (ModelTree.Put (\new -> ModelTree.apply put (Workers.StudyPicture new))) a0

        Workers.SyncthingList a0 ->
            ModelTree.largeData ModelTree.bytes (ModelTree.Put (\new -> ModelTree.apply put (Workers.SyncthingList new))) a0

        Workers.SyncthingRead a0 a1 ->
            case i of
                0 ->
                    tree_Syncthing_Types_Kind (ModelTree.Put (\new -> ModelTree.apply put (Workers.SyncthingRead new a1))) a0

                _ ->
                    ModelTree.largeData ModelTree.bytes (ModelTree.Put (\new -> ModelTree.apply put (Workers.SyncthingRead a0 new))) a1

        Workers.UnlockPicture a0 a1 a2 ->
            case i of
                0 ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (Workers.UnlockPicture new a1 a2))) a0

                1 ->
                    ModelTree.bytes (ModelTree.Put (\new -> ModelTree.apply put (Workers.UnlockPicture a0 new a2))) a1

                _ ->
                    ModelTree.largeData ModelTree.bytes (ModelTree.Put (\new -> ModelTree.apply put (Workers.UnlockPicture a0 a1 new))) a2

        Workers.ShieldFile a0 a1 ->
            case i of
                0 ->
                    (\put1 value1 -> ModelTree.fields [ ( "key", \() -> ModelTree.bytes (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | key = x1 })) value1.key ), ( "iv", \() -> ModelTree.bytes (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | iv = x1 })) value1.iv ) ]) (ModelTree.Put (\new -> ModelTree.apply put (Workers.ShieldFile new a1))) a0

                _ ->
                    ModelTree.largeData ModelTree.bytes (ModelTree.Put (\new -> ModelTree.apply put (Workers.ShieldFile a0 new))) a1

        Workers.WorkOutChessMove a0 ->
            tree_Chess_Bot_Job (ModelTree.Put (\new -> ModelTree.apply put (Workers.WorkOutChessMove new))) a0

        Workers.WorkOutGoMove a0 ->
            tree_GoGame_Bot_Job (ModelTree.Put (\new -> ModelTree.apply put (Workers.WorkOutGoMove new))) a0

        Workers.UnpackWad a0 ->
            tree_Doom_Wads_Packed (ModelTree.Put (\new -> ModelTree.apply put (Workers.UnpackWad new))) a0


tree_WorldMap_Marker put value =
    ModelTree.record [ "place", "picture" ] (field_WorldMap_Marker put value)


field_WorldMap_Marker put value i =
    case i of
        0 ->
            tree_WorldMap_Api_Place (ModelTree.Put (\x -> ModelTree.apply put { value | place = x })) value.place

        _ ->
            ModelTree.maybe (ModelTree.largeData tree_WebViewer_Picture_Picture) (ModelTree.Put (\x -> ModelTree.apply put { value | picture = x })) value.picture


tree_WorldMap_Model put value =
    ModelTree.record [ "x", "y", "zoom", "zoomScrolled", "dragging", "tiles", "refused", "typed", "search", "searches", "marker" ] (field_WorldMap_Model put value)


field_WorldMap_Model put value i =
    case i of
        0 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | x = x })) value.x

        1 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | y = x })) value.y

        2 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | zoom = x })) value.zoom

        3 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | zoomScrolled = x })) value.zoomScrolled

        4 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | dragging = x })) value.dragging

        5 ->
            ModelTree.seqDict tree_WorldMap_TileId tree_WorldMap_Tile (ModelTree.Put (\x -> ModelTree.apply put { value | tiles = x })) value.tiles

        6 ->
            ModelTree.maybe ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | refused = x })) value.refused

        7 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | typed = x })) value.typed

        8 ->
            tree_WorldMap_Search (ModelTree.Put (\x -> ModelTree.apply put { value | search = x })) value.search

        9 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | searches = x })) value.searches

        _ ->
            ModelTree.maybe tree_WorldMap_Marker (ModelTree.Put (\x -> ModelTree.apply put { value | marker = x })) value.marker


tree_WorldMap_Search put value =
    case value of
        WorldMap.NoSearch ->
            ModelTree.variant "NoSearch" 0 (args_WorldMap_Search put value) names_WorldMap_Search (choose_WorldMap_Search put)

        WorldMap.Searching _ _ ->
            ModelTree.variant "Searching" 2 (args_WorldMap_Search put value) names_WorldMap_Search (choose_WorldMap_Search put)

        WorldMap.Found _ _ ->
            ModelTree.variant "Found" 2 (args_WorldMap_Search put value) names_WorldMap_Search (choose_WorldMap_Search put)

        WorldMap.SearchFailed _ ->
            ModelTree.variant "SearchFailed" 1 (args_WorldMap_Search put value) names_WorldMap_Search (choose_WorldMap_Search put)


args_WorldMap_Search put value i =
    case value of
        WorldMap.NoSearch ->
            ModelTree.noChild i

        WorldMap.Searching a0 a1 ->
            case i of
                0 ->
                    ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (WorldMap.Searching new a1))) a0

                _ ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (WorldMap.Searching a0 new))) a1

        WorldMap.Found a0 a1 ->
            case i of
                0 ->
                    ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (WorldMap.Found new a1))) a0

                _ ->
                    ModelTree.list tree_WorldMap_Api_Place (ModelTree.Put (\new -> ModelTree.apply put (WorldMap.Found a0 new))) a1

        WorldMap.SearchFailed a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (WorldMap.SearchFailed new))) a0


names_WorldMap_Search =
    [ "NoSearch"
    ]


choose_WorldMap_Search put _ =
    ModelTree.apply put WorldMap.NoSearch


tree_WorldMap_Tile put value =
    ModelTree.record [ "picture", "asked", "state" ] (field_WorldMap_Tile put value)


field_WorldMap_Tile put value i =
    case i of
        0 ->
            ModelTree.maybe (ModelTree.largeData tree_WebViewer_Picture_Picture) (ModelTree.Put (\x -> ModelTree.apply put { value | picture = x })) value.picture

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | asked = x })) value.asked

        _ ->
            tree_WorldMap_TileState (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state


tree_WorldMap_TileId put value =
    ModelTree.record [ "zoom", "x", "y" ] (field_WorldMap_TileId put value)


field_WorldMap_TileId put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | zoom = x })) value.zoom

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | x = x })) value.x

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | y = x })) value.y


tree_WorldMap_TileState put value =
    case value of
        WorldMap.Pending ->
            ModelTree.variant "Pending" 0 ModelTree.noChild names_WorldMap_TileState (choose_WorldMap_TileState put)

        WorldMap.Done ->
            ModelTree.variant "Done" 0 ModelTree.noChild names_WorldMap_TileState (choose_WorldMap_TileState put)

        WorldMap.Failed ->
            ModelTree.variant "Failed" 0 ModelTree.noChild names_WorldMap_TileState (choose_WorldMap_TileState put)


names_WorldMap_TileState =
    [ "Pending"
    , "Done"
    , "Failed"
    ]


choose_WorldMap_TileState put i =
    case i of
        0 ->
            ModelTree.apply put WorldMap.Pending

        1 ->
            ModelTree.apply put WorldMap.Done

        _ ->
            ModelTree.apply put WorldMap.Failed


tree_WorldMap_Api_Place put value =
    ModelTree.record [ "name", "detail", "lat", "lon", "area" ] (field_WorldMap_Api_Place put value)


field_WorldMap_Api_Place put value i =
    case i of
        0 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | detail = x })) value.detail

        2 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | lat = x })) value.lat

        3 ->
            ModelTree.float (ModelTree.Put (\x -> ModelTree.apply put { value | lon = x })) value.lon

        _ ->
            ModelTree.maybe (\put1 value1 -> ModelTree.fields [ ( "west", \() -> ModelTree.float (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | west = x1 })) value1.west ), ( "north", \() -> ModelTree.float (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | north = x1 })) value1.north ), ( "east", \() -> ModelTree.float (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | east = x1 })) value1.east ), ( "south", \() -> ModelTree.float (ModelTree.Put (\x1 -> ModelTree.apply put1 { value1 | south = x1 })) value1.south ) ]) (ModelTree.Put (\x -> ModelTree.apply put { value | area = x })) value.area


tree_WorldMap_Types_UiId put value =
    case value of
        WorldMap.Types.SearchInput ->
            ModelTree.variant "SearchInput" 0 (args_WorldMap_Types_UiId put value) names_WorldMap_Types_UiId (choose_WorldMap_Types_UiId put)

        WorldMap.Types.SearchButton ->
            ModelTree.variant "SearchButton" 0 (args_WorldMap_Types_UiId put value) names_WorldMap_Types_UiId (choose_WorldMap_Types_UiId put)

        WorldMap.Types.ZoomInButton ->
            ModelTree.variant "ZoomInButton" 0 (args_WorldMap_Types_UiId put value) names_WorldMap_Types_UiId (choose_WorldMap_Types_UiId put)

        WorldMap.Types.ZoomOutButton ->
            ModelTree.variant "ZoomOutButton" 0 (args_WorldMap_Types_UiId put value) names_WorldMap_Types_UiId (choose_WorldMap_Types_UiId put)

        WorldMap.Types.Canvas ->
            ModelTree.variant "Canvas" 0 (args_WorldMap_Types_UiId put value) names_WorldMap_Types_UiId (choose_WorldMap_Types_UiId put)

        WorldMap.Types.ResultButton _ ->
            ModelTree.variant "ResultButton" 1 (args_WorldMap_Types_UiId put value) names_WorldMap_Types_UiId (choose_WorldMap_Types_UiId put)

        WorldMap.Types.ResultsCloseButton ->
            ModelTree.variant "ResultsCloseButton" 0 (args_WorldMap_Types_UiId put value) names_WorldMap_Types_UiId (choose_WorldMap_Types_UiId put)


args_WorldMap_Types_UiId put value i =
    case value of
        WorldMap.Types.SearchInput ->
            ModelTree.noChild i

        WorldMap.Types.SearchButton ->
            ModelTree.noChild i

        WorldMap.Types.ZoomInButton ->
            ModelTree.noChild i

        WorldMap.Types.ZoomOutButton ->
            ModelTree.noChild i

        WorldMap.Types.Canvas ->
            ModelTree.noChild i

        WorldMap.Types.ResultButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (WorldMap.Types.ResultButton new))) a0

        WorldMap.Types.ResultsCloseButton ->
            ModelTree.noChild i


names_WorldMap_Types_UiId =
    [ "SearchInput"
    , "SearchButton"
    , "ZoomInButton"
    , "ZoomOutButton"
    , "Canvas"
    , "ResultsCloseButton"
    ]


choose_WorldMap_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put WorldMap.Types.SearchInput

        1 ->
            ModelTree.apply put WorldMap.Types.SearchButton

        2 ->
            ModelTree.apply put WorldMap.Types.ZoomInButton

        3 ->
            ModelTree.apply put WorldMap.Types.ZoomOutButton

        4 ->
            ModelTree.apply put WorldMap.Types.Canvas

        _ ->
            ModelTree.apply put WorldMap.Types.ResultsCloseButton


tree_YouTube_Model put value =
    ModelTree.record [ "visit", "back", "forward", "player", "subscriptions", "feeds", "feedRequests", "history", "filter", "hiddenChannels", "nameRequests", "hiddenThumbnails", "quality", "fillsWindow", "showsSubtitles", "subtitles", "hasCopiedLink", "pictures", "avatarRequests", "counter" ] (field_YouTube_Model put value)


field_YouTube_Model put value i =
    case i of
        0 ->
            tree_YouTube_Visit (ModelTree.Put (\x -> ModelTree.apply put { value | visit = x })) value.visit

        1 ->
            ModelTree.list tree_YouTube_Visit (ModelTree.Put (\x -> ModelTree.apply put { value | back = x })) value.back

        2 ->
            ModelTree.list tree_YouTube_Visit (ModelTree.Put (\x -> ModelTree.apply put { value | forward = x })) value.forward

        3 ->
            ModelTree.maybe (ModelTree.opaqueTree "YouTube.Player.Player") (ModelTree.Put (\x -> ModelTree.apply put { value | player = x })) value.player

        4 ->
            ModelTree.list tree_YouTube_Api_Channel (ModelTree.Put (\x -> ModelTree.apply put { value | subscriptions = x })) value.subscriptions

        5 ->
            ModelTree.seqDict tree_YouTube_Types_ChannelId (ModelTree.list tree_YouTube_Api_Video) (ModelTree.Put (\x -> ModelTree.apply put { value | feeds = x })) value.feeds

        6 ->
            ModelTree.seqDict ModelTree.int tree_YouTube_Types_ChannelId (ModelTree.Put (\x -> ModelTree.apply put { value | feedRequests = x })) value.feedRequests

        7 ->
            ModelTree.list tree_YouTube_Watched (ModelTree.Put (\x -> ModelTree.apply put { value | history = x })) value.history

        8 ->
            tree_YouTube_Types_Filter (ModelTree.Put (\x -> ModelTree.apply put { value | filter = x })) value.filter

        9 ->
            ModelTree.seqDict tree_YouTube_Types_ChannelId ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | hiddenChannels = x })) value.hiddenChannels

        10 ->
            ModelTree.seqDict ModelTree.int tree_YouTube_Types_ChannelId (ModelTree.Put (\x -> ModelTree.apply put { value | nameRequests = x })) value.nameRequests

        11 ->
            ModelTree.seqSet tree_YouTube_Types_ChannelId (ModelTree.Put (\x -> ModelTree.apply put { value | hiddenThumbnails = x })) value.hiddenThumbnails

        12 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | quality = x })) value.quality

        13 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | fillsWindow = x })) value.fillsWindow

        14 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | showsSubtitles = x })) value.showsSubtitles

        15 ->
            tree_YouTube_Subtitles (ModelTree.Put (\x -> ModelTree.apply put { value | subtitles = x })) value.subtitles

        16 ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | hasCopiedLink = x })) value.hasCopiedLink

        17 ->
            ModelTree.seqDict tree_YouTube_PictureAddress tree_YouTube_PictureEntry (ModelTree.Put (\x -> ModelTree.apply put { value | pictures = x })) value.pictures

        18 ->
            ModelTree.seqDict ModelTree.int tree_YouTube_Types_ChannelId (ModelTree.Put (\x -> ModelTree.apply put { value | avatarRequests = x })) value.avatarRequests

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | counter = x })) value.counter


tree_YouTube_Page put value =
    case value of
        YouTube.SubscriptionsPage ->
            ModelTree.variant "SubscriptionsPage" 0 (args_YouTube_Page put value) names_YouTube_Page (choose_YouTube_Page put)

        YouTube.HistoryPage ->
            ModelTree.variant "HistoryPage" 0 (args_YouTube_Page put value) names_YouTube_Page (choose_YouTube_Page put)

        YouTube.ResultsPage _ ->
            ModelTree.variant "ResultsPage" 1 (args_YouTube_Page put value) names_YouTube_Page (choose_YouTube_Page put)

        YouTube.BilibiliResultsPage _ ->
            ModelTree.variant "BilibiliResultsPage" 1 (args_YouTube_Page put value) names_YouTube_Page (choose_YouTube_Page put)

        YouTube.BilibiliPage ->
            ModelTree.variant "BilibiliPage" 0 (args_YouTube_Page put value) names_YouTube_Page (choose_YouTube_Page put)

        YouTube.ChannelPage _ ->
            ModelTree.variant "ChannelPage" 1 (args_YouTube_Page put value) names_YouTube_Page (choose_YouTube_Page put)

        YouTube.WatchPage _ ->
            ModelTree.variant "WatchPage" 1 (args_YouTube_Page put value) names_YouTube_Page (choose_YouTube_Page put)

        YouTube.OptionsPage ->
            ModelTree.variant "OptionsPage" 0 (args_YouTube_Page put value) names_YouTube_Page (choose_YouTube_Page put)


args_YouTube_Page put value i =
    case value of
        YouTube.SubscriptionsPage ->
            ModelTree.noChild i

        YouTube.HistoryPage ->
            ModelTree.noChild i

        YouTube.ResultsPage a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (YouTube.ResultsPage new))) a0

        YouTube.BilibiliResultsPage a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (YouTube.BilibiliResultsPage new))) a0

        YouTube.BilibiliPage ->
            ModelTree.noChild i

        YouTube.ChannelPage a0 ->
            tree_YouTube_Types_ChannelId (ModelTree.Put (\new -> ModelTree.apply put (YouTube.ChannelPage new))) a0

        YouTube.WatchPage a0 ->
            tree_YouTube_Api_Video (ModelTree.Put (\new -> ModelTree.apply put (YouTube.WatchPage new))) a0

        YouTube.OptionsPage ->
            ModelTree.noChild i


names_YouTube_Page =
    [ "SubscriptionsPage"
    , "HistoryPage"
    , "BilibiliPage"
    , "OptionsPage"
    ]


choose_YouTube_Page put i =
    case i of
        0 ->
            ModelTree.apply put YouTube.SubscriptionsPage

        1 ->
            ModelTree.apply put YouTube.HistoryPage

        2 ->
            ModelTree.apply put YouTube.BilibiliPage

        _ ->
            ModelTree.apply put YouTube.OptionsPage


tree_YouTube_PictureAddress put value =
    case value of
        YouTube.PictureAddress _ ->
            ModelTree.variant "PictureAddress" 1 (args_YouTube_PictureAddress put value) [] (ModelTree.unchanged put value)


args_YouTube_PictureAddress put value i =
    case value of
        YouTube.PictureAddress a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (YouTube.PictureAddress new))) a0


tree_YouTube_PictureEntry put value =
    ModelTree.record [ "number", "state" ] (field_YouTube_PictureEntry put value)


field_YouTube_PictureEntry put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        _ ->
            ModelTree.opaqueTree "YouTube.PictureState" (ModelTree.Put (\x -> ModelTree.apply put { value | state = x })) value.state


tree_YouTube_Subtitles put value =
    case value of
        YouTube.NotAsked ->
            ModelTree.variant "NotAsked" 0 (args_YouTube_Subtitles put value) names_YouTube_Subtitles (choose_YouTube_Subtitles put)

        YouTube.WaitingForSubtitles _ ->
            ModelTree.variant "WaitingForSubtitles" 1 (args_YouTube_Subtitles put value) names_YouTube_Subtitles (choose_YouTube_Subtitles put)

        YouTube.GotSubtitles _ ->
            ModelTree.variant "GotSubtitles" 1 (args_YouTube_Subtitles put value) names_YouTube_Subtitles (choose_YouTube_Subtitles put)

        YouTube.SubtitlesFailed _ ->
            ModelTree.variant "SubtitlesFailed" 1 (args_YouTube_Subtitles put value) names_YouTube_Subtitles (choose_YouTube_Subtitles put)


args_YouTube_Subtitles put value i =
    case value of
        YouTube.NotAsked ->
            ModelTree.noChild i

        YouTube.WaitingForSubtitles a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (YouTube.WaitingForSubtitles new))) a0

        YouTube.GotSubtitles a0 ->
            ModelTree.list tree_YouTube_Subtitles_Subtitle (ModelTree.Put (\new -> ModelTree.apply put (YouTube.GotSubtitles new))) a0

        YouTube.SubtitlesFailed a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (YouTube.SubtitlesFailed new))) a0


names_YouTube_Subtitles =
    [ "NotAsked"
    ]


choose_YouTube_Subtitles put _ =
    ModelTree.apply put YouTube.NotAsked


tree_YouTube_Visit put value =
    ModelTree.record [ "number", "page", "channel", "items", "more", "waiting", "error" ] (field_YouTube_Visit put value)


field_YouTube_Visit put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | number = x })) value.number

        1 ->
            tree_YouTube_Page (ModelTree.Put (\x -> ModelTree.apply put { value | page = x })) value.page

        2 ->
            ModelTree.maybe tree_YouTube_Api_Channel (ModelTree.Put (\x -> ModelTree.apply put { value | channel = x })) value.channel

        3 ->
            ModelTree.list tree_YouTube_Api_Item (ModelTree.Put (\x -> ModelTree.apply put { value | items = x })) value.items

        4 ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | more = x })) value.more

        5 ->
            ModelTree.opaqueTree "YouTube.Waiting" (ModelTree.Put (\x -> ModelTree.apply put { value | waiting = x })) value.waiting

        _ ->
            ModelTree.maybe ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | error = x })) value.error


tree_YouTube_Watched put value =
    ModelTree.record [ "video", "position" ] (field_YouTube_Watched put value)


field_YouTube_Watched put value i =
    case i of
        0 ->
            tree_YouTube_Api_Video (ModelTree.Put (\x -> ModelTree.apply put { value | video = x })) value.video

        _ ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | position = x })) value.position


tree_YouTube_Api_Age put value =
    case value of
        YouTube.Api.Ago _ ->
            ModelTree.variant "Ago" 1 (args_YouTube_Api_Age put value) [] (ModelTree.unchanged put value)

        YouTube.Api.At _ ->
            ModelTree.variant "At" 1 (args_YouTube_Api_Age put value) [] (ModelTree.unchanged put value)


args_YouTube_Api_Age put value i =
    case value of
        YouTube.Api.Ago a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Api.Ago new))) a0

        YouTube.Api.At a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Api.At new))) a0


tree_YouTube_Api_Channel put value =
    ModelTree.record [ "id", "name", "about", "avatar" ] (field_YouTube_Api_Channel put value)


field_YouTube_Api_Channel put value i =
    case i of
        0 ->
            tree_YouTube_Types_ChannelId (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | name = x })) value.name

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | about = x })) value.about

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | avatar = x })) value.avatar


tree_YouTube_Api_Item put value =
    case value of
        YouTube.Api.VideoItem _ ->
            ModelTree.variant "VideoItem" 1 (args_YouTube_Api_Item put value) [] (ModelTree.unchanged put value)

        YouTube.Api.ChannelItem _ ->
            ModelTree.variant "ChannelItem" 1 (args_YouTube_Api_Item put value) [] (ModelTree.unchanged put value)


args_YouTube_Api_Item put value i =
    case value of
        YouTube.Api.VideoItem a0 ->
            tree_YouTube_Api_Video (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Api.VideoItem new))) a0

        YouTube.Api.ChannelItem a0 ->
            tree_YouTube_Api_Channel (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Api.ChannelItem new))) a0


tree_YouTube_Api_Video put value =
    ModelTree.record [ "id", "title", "channel", "channelId", "thumbnail", "length", "views", "age", "isShort" ] (field_YouTube_Api_Video put value)


field_YouTube_Api_Video put value i =
    case i of
        0 ->
            tree_YouTube_Types_VideoId (ModelTree.Put (\x -> ModelTree.apply put { value | id = x })) value.id

        1 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | title = x })) value.title

        2 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | channel = x })) value.channel

        3 ->
            ModelTree.maybe tree_YouTube_Types_ChannelId (ModelTree.Put (\x -> ModelTree.apply put { value | channelId = x })) value.channelId

        4 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | thumbnail = x })) value.thumbnail

        5 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | length = x })) value.length

        6 ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | views = x })) value.views

        7 ->
            tree_YouTube_Api_Age (ModelTree.Put (\x -> ModelTree.apply put { value | age = x })) value.age

        _ ->
            ModelTree.bool (ModelTree.Put (\x -> ModelTree.apply put { value | isShort = x })) value.isShort


tree_YouTube_Subtitles_Subtitle put value =
    ModelTree.record [ "from", "until", "text" ] (field_YouTube_Subtitles_Subtitle put value)


field_YouTube_Subtitles_Subtitle put value i =
    case i of
        0 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | from = x })) value.from

        1 ->
            ModelTree.int (ModelTree.Put (\x -> ModelTree.apply put { value | until = x })) value.until

        _ ->
            ModelTree.string (ModelTree.Put (\x -> ModelTree.apply put { value | text = x })) value.text


tree_YouTube_Types_ChannelId put value =
    case value of
        YouTube.Types.YouTubeChannel _ ->
            ModelTree.variant "YouTubeChannel" 1 (args_YouTube_Types_ChannelId put value) [] (ModelTree.unchanged put value)

        YouTube.Types.VimeoChannel _ ->
            ModelTree.variant "VimeoChannel" 1 (args_YouTube_Types_ChannelId put value) [] (ModelTree.unchanged put value)


args_YouTube_Types_ChannelId put value i =
    case value of
        YouTube.Types.YouTubeChannel a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Types.YouTubeChannel new))) a0

        YouTube.Types.VimeoChannel a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Types.VimeoChannel new))) a0


tree_YouTube_Types_Filter put value =
    case value of
        YouTube.Types.AllVideos ->
            ModelTree.variant "AllVideos" 0 ModelTree.noChild names_YouTube_Types_Filter (choose_YouTube_Types_Filter put)

        YouTube.Types.NormalVideos ->
            ModelTree.variant "NormalVideos" 0 ModelTree.noChild names_YouTube_Types_Filter (choose_YouTube_Types_Filter put)

        YouTube.Types.ShortVideos ->
            ModelTree.variant "ShortVideos" 0 ModelTree.noChild names_YouTube_Types_Filter (choose_YouTube_Types_Filter put)


names_YouTube_Types_Filter =
    [ "AllVideos"
    , "NormalVideos"
    , "ShortVideos"
    ]


choose_YouTube_Types_Filter put i =
    case i of
        0 ->
            ModelTree.apply put YouTube.Types.AllVideos

        1 ->
            ModelTree.apply put YouTube.Types.NormalVideos

        _ ->
            ModelTree.apply put YouTube.Types.ShortVideos


tree_YouTube_Types_UiId put value =
    case value of
        YouTube.Types.SearchInput ->
            ModelTree.variant "SearchInput" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.SearchButton ->
            ModelTree.variant "SearchButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.SearchBilibiliButton ->
            ModelTree.variant "SearchBilibiliButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.BackButton ->
            ModelTree.variant "BackButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.ForwardButton ->
            ModelTree.variant "ForwardButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.SubscriptionsButton ->
            ModelTree.variant "SubscriptionsButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.HistoryButton ->
            ModelTree.variant "HistoryButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.BilibiliButton ->
            ModelTree.variant "BilibiliButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.VimeoButton ->
            ModelTree.variant "VimeoButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.RefreshButton ->
            ModelTree.variant "RefreshButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.MoreButton ->
            ModelTree.variant "MoreButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.PageViewport _ ->
            ModelTree.variant "PageViewport" 1 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.RelatedViewport ->
            ModelTree.variant "RelatedViewport" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.ItemButton _ ->
            ModelTree.variant "ItemButton" 1 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.ItemChannelButton _ ->
            ModelTree.variant "ItemChannelButton" 1 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.ChannelButton _ ->
            ModelTree.variant "ChannelButton" 1 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.SubscribeButton ->
            ModelTree.variant "SubscribeButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.CopyLinkButton ->
            ModelTree.variant "CopyLinkButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.ClearHistoryButton ->
            ModelTree.variant "ClearHistoryButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.FilterButton _ ->
            ModelTree.variant "FilterButton" 1 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.HideChannelButton _ ->
            ModelTree.variant "HideChannelButton" 1 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.UnhideChannelButton _ ->
            ModelTree.variant "UnhideChannelButton" 1 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.HideThumbnailsButton _ ->
            ModelTree.variant "HideThumbnailsButton" 1 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.ChannelThumbnailsButton ->
            ModelTree.variant "ChannelThumbnailsButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.OptionsButton ->
            ModelTree.variant "OptionsButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.OptionsViewport ->
            ModelTree.variant "OptionsViewport" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.Picture ->
            ModelTree.variant "Picture" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.PlayButton ->
            ModelTree.variant "PlayButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.SeekBar ->
            ModelTree.variant "SeekBar" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.MuteButton ->
            ModelTree.variant "MuteButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.VolumeSlider ->
            ModelTree.variant "VolumeSlider" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.WideButton ->
            ModelTree.variant "WideButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.SubtitlesButton ->
            ModelTree.variant "SubtitlesButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.QualityButton _ ->
            ModelTree.variant "QualityButton" 1 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.TryAgainButton ->
            ModelTree.variant "TryAgainButton" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)

        YouTube.Types.TextLink ->
            ModelTree.variant "TextLink" 0 (args_YouTube_Types_UiId put value) names_YouTube_Types_UiId (choose_YouTube_Types_UiId put)


args_YouTube_Types_UiId put value i =
    case value of
        YouTube.Types.SearchInput ->
            ModelTree.noChild i

        YouTube.Types.SearchButton ->
            ModelTree.noChild i

        YouTube.Types.SearchBilibiliButton ->
            ModelTree.noChild i

        YouTube.Types.BackButton ->
            ModelTree.noChild i

        YouTube.Types.ForwardButton ->
            ModelTree.noChild i

        YouTube.Types.SubscriptionsButton ->
            ModelTree.noChild i

        YouTube.Types.HistoryButton ->
            ModelTree.noChild i

        YouTube.Types.BilibiliButton ->
            ModelTree.noChild i

        YouTube.Types.VimeoButton ->
            ModelTree.noChild i

        YouTube.Types.RefreshButton ->
            ModelTree.noChild i

        YouTube.Types.MoreButton ->
            ModelTree.noChild i

        YouTube.Types.PageViewport a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Types.PageViewport new))) a0

        YouTube.Types.RelatedViewport ->
            ModelTree.noChild i

        YouTube.Types.ItemButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Types.ItemButton new))) a0

        YouTube.Types.ItemChannelButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Types.ItemChannelButton new))) a0

        YouTube.Types.ChannelButton a0 ->
            tree_YouTube_Types_ChannelId (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Types.ChannelButton new))) a0

        YouTube.Types.SubscribeButton ->
            ModelTree.noChild i

        YouTube.Types.CopyLinkButton ->
            ModelTree.noChild i

        YouTube.Types.ClearHistoryButton ->
            ModelTree.noChild i

        YouTube.Types.FilterButton a0 ->
            tree_YouTube_Types_Filter (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Types.FilterButton new))) a0

        YouTube.Types.HideChannelButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Types.HideChannelButton new))) a0

        YouTube.Types.UnhideChannelButton a0 ->
            tree_YouTube_Types_ChannelId (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Types.UnhideChannelButton new))) a0

        YouTube.Types.HideThumbnailsButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Types.HideThumbnailsButton new))) a0

        YouTube.Types.ChannelThumbnailsButton ->
            ModelTree.noChild i

        YouTube.Types.OptionsButton ->
            ModelTree.noChild i

        YouTube.Types.OptionsViewport ->
            ModelTree.noChild i

        YouTube.Types.Picture ->
            ModelTree.noChild i

        YouTube.Types.PlayButton ->
            ModelTree.noChild i

        YouTube.Types.SeekBar ->
            ModelTree.noChild i

        YouTube.Types.MuteButton ->
            ModelTree.noChild i

        YouTube.Types.VolumeSlider ->
            ModelTree.noChild i

        YouTube.Types.WideButton ->
            ModelTree.noChild i

        YouTube.Types.SubtitlesButton ->
            ModelTree.noChild i

        YouTube.Types.QualityButton a0 ->
            ModelTree.int (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Types.QualityButton new))) a0

        YouTube.Types.TryAgainButton ->
            ModelTree.noChild i

        YouTube.Types.TextLink ->
            ModelTree.noChild i


names_YouTube_Types_UiId =
    [ "SearchInput"
    , "SearchButton"
    , "SearchBilibiliButton"
    , "BackButton"
    , "ForwardButton"
    , "SubscriptionsButton"
    , "HistoryButton"
    , "BilibiliButton"
    , "VimeoButton"
    , "RefreshButton"
    , "MoreButton"
    , "RelatedViewport"
    , "SubscribeButton"
    , "CopyLinkButton"
    , "ClearHistoryButton"
    , "ChannelThumbnailsButton"
    , "OptionsButton"
    , "OptionsViewport"
    , "Picture"
    , "PlayButton"
    , "SeekBar"
    , "MuteButton"
    , "VolumeSlider"
    , "WideButton"
    , "SubtitlesButton"
    , "TryAgainButton"
    , "TextLink"
    ]


choose_YouTube_Types_UiId put i =
    case i of
        0 ->
            ModelTree.apply put YouTube.Types.SearchInput

        1 ->
            ModelTree.apply put YouTube.Types.SearchButton

        2 ->
            ModelTree.apply put YouTube.Types.SearchBilibiliButton

        3 ->
            ModelTree.apply put YouTube.Types.BackButton

        4 ->
            ModelTree.apply put YouTube.Types.ForwardButton

        5 ->
            ModelTree.apply put YouTube.Types.SubscriptionsButton

        6 ->
            ModelTree.apply put YouTube.Types.HistoryButton

        7 ->
            ModelTree.apply put YouTube.Types.BilibiliButton

        8 ->
            ModelTree.apply put YouTube.Types.VimeoButton

        9 ->
            ModelTree.apply put YouTube.Types.RefreshButton

        10 ->
            ModelTree.apply put YouTube.Types.MoreButton

        11 ->
            ModelTree.apply put YouTube.Types.RelatedViewport

        12 ->
            ModelTree.apply put YouTube.Types.SubscribeButton

        13 ->
            ModelTree.apply put YouTube.Types.CopyLinkButton

        14 ->
            ModelTree.apply put YouTube.Types.ClearHistoryButton

        15 ->
            ModelTree.apply put YouTube.Types.ChannelThumbnailsButton

        16 ->
            ModelTree.apply put YouTube.Types.OptionsButton

        17 ->
            ModelTree.apply put YouTube.Types.OptionsViewport

        18 ->
            ModelTree.apply put YouTube.Types.Picture

        19 ->
            ModelTree.apply put YouTube.Types.PlayButton

        20 ->
            ModelTree.apply put YouTube.Types.SeekBar

        21 ->
            ModelTree.apply put YouTube.Types.MuteButton

        22 ->
            ModelTree.apply put YouTube.Types.VolumeSlider

        23 ->
            ModelTree.apply put YouTube.Types.WideButton

        24 ->
            ModelTree.apply put YouTube.Types.SubtitlesButton

        25 ->
            ModelTree.apply put YouTube.Types.TryAgainButton

        _ ->
            ModelTree.apply put YouTube.Types.TextLink


tree_YouTube_Types_VideoId put value =
    case value of
        YouTube.Types.YouTubeVideo _ ->
            ModelTree.variant "YouTubeVideo" 1 (args_YouTube_Types_VideoId put value) [] (ModelTree.unchanged put value)

        YouTube.Types.VimeoVideo _ ->
            ModelTree.variant "VimeoVideo" 1 (args_YouTube_Types_VideoId put value) [] (ModelTree.unchanged put value)

        YouTube.Types.BilibiliVideo _ ->
            ModelTree.variant "BilibiliVideo" 1 (args_YouTube_Types_VideoId put value) [] (ModelTree.unchanged put value)


args_YouTube_Types_VideoId put value i =
    case value of
        YouTube.Types.YouTubeVideo a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Types.YouTubeVideo new))) a0

        YouTube.Types.VimeoVideo a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Types.VimeoVideo new))) a0

        YouTube.Types.BilibiliVideo a0 ->
            ModelTree.string (ModelTree.Put (\new -> ModelTree.apply put (YouTube.Types.BilibiliVideo new))) a0
