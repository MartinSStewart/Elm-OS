module Evergreen.V59.AtChat.CustomEmoji exposing (..)

import Evergreen.V59.AtChat.CssPixels as CssPixels exposing (CssPixels)
import Evergreen.V59.AtChat.FileStatus as FileStatus exposing (FileHash)
import Evergreen.V59.AtChat.Id as Id exposing (CustomEmojiId, Id)
import Evergreen.V59.AtChat.Sticker as Sticker
import Evergreen.V59.Coord exposing (Coord)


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
