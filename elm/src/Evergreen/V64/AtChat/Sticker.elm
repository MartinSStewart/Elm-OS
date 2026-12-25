module Evergreen.V64.AtChat.Sticker exposing (..)

import Evergreen.V59.AtChat.CssPixels as CssPixels exposing (CssPixels)
import Evergreen.V59.AtChat.Discord as Discord exposing (StickerFormatType)
import Evergreen.V59.AtChat.Id as Id exposing (Id, StickerId)
import Evergreen.V64.AtChat.FileStatus as FileStatus exposing (FileHash)
import Evergreen.V64.AtChat.Id as Id
import Evergreen.V64.Coord exposing (Coord)


type StickerUrl
    = StickerInternal FileHash (Maybe (Coord CssPixels))
    | -- For copyright reasons we don't want to store the actual images for Discord's standard stickers on our server
      DiscordStandardSticker (Discord.Id Discord.StickerId)
    | StickerLoading


type alias StickerData =
    { url : StickerUrl
    , name : String
    , format : StickerFormatType
    }
