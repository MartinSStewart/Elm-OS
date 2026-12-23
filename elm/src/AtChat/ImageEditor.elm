module AtChat.ImageEditor exposing
    ( ToBackend(..)
    , ToFrontend(..)
    )

import AtChat.FileStatus as FileStatus exposing (FileHash)
import AtChat.Id as Id exposing (GuildId, Id)


type ToBackend
    = ChangeUserAvatarRequest (Maybe FileHash)
    | ChangeGuildIconRequest (Id GuildId) (Maybe FileHash)


type ToFrontend
    = ChangeUserAvatarResponse
    | ChangeGuildIconResponse (Id GuildId)
