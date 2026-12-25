module AtChat.HttpUrl exposing (Url(..), toHttpUrl)

{-| Everything the at-chat app asks servers for (see HttpUrl). Not called AtChat.Url like the other apps'
modules, as at-chat has a module of that name.
-}

import AtChat.Call
import AtChat.Id
import HttpUrl exposing (HttpUrl)


type Url
    = -- What the app and at-chat's server say to each other.
      Server
    | -- The room of a call, for this user, with their client id.
      CallRoom (AtChat.Id.Id AtChat.Id.UserId) String AtChat.Call.CallId
    | UploadFile
    | UploadEncryptedFile
    | -- A picture in a message or a person's or guild's, by its address.
      Picture String


toHttpUrl : Url -> HttpUrl
toHttpUrl url =
    HttpUrl.on
        [ "at-chat.app" ]
        (case url of
            Server ->
                "wss://at-chat.app/_w"

            CallRoom userId lamderaId callId ->
                callAddress userId lamderaId callId

            UploadFile ->
                "https://at-chat.app/file/upload"

            UploadEncryptedFile ->
                "https://at-chat.app/file/upload-encrypted"

            Picture address ->
                address
        )


{-| The address of a call's room. A direct message's room is named by both people, so that it is
the same at both ends.
-}
callAddress : AtChat.Id.Id AtChat.Id.UserId -> String -> AtChat.Call.CallId -> String
callAddress userId lamderaId callId =
    let
        room : String
        room =
            case callId of
                AtChat.Call.DmRoomId { otherUserId } ->
                    String.fromInt (min (AtChat.Id.toInt userId) (AtChat.Id.toInt otherUserId))
                        ++ "-"
                        ++ String.fromInt (max (AtChat.Id.toInt userId) (AtChat.Id.toInt otherUserId))

                AtChat.Call.GuildRoomId id ->
                    "guild-" ++ AtChat.Id.toString id.guildId ++ "-" ++ AtChat.Id.toString id.channelId

        encodedId : String
        encodedId =
            lamderaId
                |> String.replace "+" "%2B"
                |> String.replace "/" "%2F"
                |> String.replace "=" "%3D"
    in
    "wss://at-chat.app/file/websocket/" ++ room ++ "?clientId=" ++ encodedId
