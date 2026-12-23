module AtChat.Call exposing
    ( CallId(..)
    , ConnectionId
    , LocalChange(..)
    , RecordingStatus(..)
    , RemoteCallData
    , ServerChange(..)
    )

import AtChat.Effect.Lamdera as Lamdera exposing (ClientId)
import AtChat.Effect.Time as Time
import AtChat.Id as Id exposing (Id, UserId, Viewing_ChannelId, Viewing_DmId)
import SeqSet exposing (SeqSet)


type LocalChange
    = Local_Leave Time.Posix
    | Local_SetRemoteCallData RemoteCallData
    | Local_RequestRecording
    | Local_AnswerRecording Bool
    | Local_CancelRecording


type ServerChange
    = Server_YouJoined Time.Posix CallId
    | Server_OtherJoined Time.Posix ConnectionId RemoteCallData
    | Server_Left Time.Posix ConnectionId
    | Server_SetRemoteCallData ConnectionId RemoteCallData
    | Server_RecordingChanged CallId (Maybe RecordingStatus)


{-| A call that isn't being recorded and hasn't just had a recording turned down has no
status at all. The person who asked is taken to have allowed it.
-}
type RecordingStatus
    = AskingToRecord { requestedBy : Id UserId, requestedAt : Time.Posix, allowedBy : SeqSet (Id UserId) }
    | RecordingDeclined { requestedBy : Id UserId, declinedBy : Maybe (Id UserId), declinedAt : Time.Posix }
    | RecordingSince Time.Posix


type alias RemoteCallData =
    { audioInputEnabled : Bool, videoInputEnabled : Bool, screenShareEnabled : Bool }


type alias ConnectionId =
    { roomId : CallId, otherClientId : ( Id UserId, ClientId ) }


type CallId
    = DmRoomId Viewing_DmId
    | GuildRoomId Viewing_ChannelId
