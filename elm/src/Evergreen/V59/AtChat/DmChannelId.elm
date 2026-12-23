module Evergreen.V59.AtChat.DmChannelId exposing (..)

import Evergreen.V59.AtChat.Id as Id exposing (ChannelId, GuildId, Id, UserId)


{-| OpaqueVariants
-}
type DmChannelId
    = DmChannelId (Id UserId) (Id UserId)
