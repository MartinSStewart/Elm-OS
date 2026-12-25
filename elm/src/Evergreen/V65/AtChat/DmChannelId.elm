module Evergreen.V65.AtChat.DmChannelId exposing (..)

import Evergreen.V65.AtChat.Id as Id exposing (ChannelId, GuildId, Id, UserId)


{-| OpaqueVariants
-}
type DmChannelId
    = DmChannelId (Id UserId) (Id UserId)
