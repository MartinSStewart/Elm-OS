module AtChat.DmChannelId exposing
    ( DmChannelId(..)
    , GuildOrFullDmId(..)
    )

import AtChat.Id as Id exposing (ChannelId, GuildId, Id, UserId)


{-| OpaqueVariants
-}
type DmChannelId
    = DmChannelId (Id UserId) (Id UserId)


type GuildOrFullDmId
    = GuildOrFullDmId_Guild (Id GuildId) (Id ChannelId)
    | GuildOrFullDmId_Dm DmChannelId
