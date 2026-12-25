module Evergreen.V64.AtChat.CustomEmoji exposing (..)

import Evergreen.V59.AtChat.CssPixels as CssPixels exposing (CssPixels)
import Evergreen.V59.AtChat.Id as Id exposing (CustomEmojiId, Id)
import Evergreen.V64.AtChat.FileStatus as FileStatus exposing (FileHash)
import Evergreen.V64.AtChat.Id as Id
import Evergreen.V64.AtChat.Sticker as Sticker
import Evergreen.V64.Coord exposing (Coord)


type CustomEmojiUrl
    = CustomEmojiInternal FileHash (Maybe (Coord CssPixels))
    | CustomEmojiLoading


type alias CustomEmojiData =
    { url : CustomEmojiUrl
    , name : EmojiName
    , isAnimated : Bool
    }


{-| OpaqueVariants
-}
type EmojiName
    = EmojiName String
