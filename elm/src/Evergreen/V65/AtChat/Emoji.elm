module Evergreen.V65.AtChat.Emoji exposing (..)

import Array exposing (Array)
import Evergreen.V65.AtChat.Id as Id exposing (CustomEmojiId, Id)


{-| OpaqueVariants
-}
type UnicodeEmoji
    = UnicodeEmoji String


type EmojiOrCustomEmoji
    = EmojiOrCustomEmoji_Emoji UnicodeEmoji
    | EmojiOrCustomEmoji_CustomEmoji (Id CustomEmojiId)


{-| OpaqueVariants
-}
type SkinTone
    = SkinTone1
    | SkinTone2
    | SkinTone3
    | SkinTone4
    | SkinTone5


type alias EmojiConfig =
    { skinTone : Maybe SkinTone
    , lastUsedEmojis : Array EmojiOrCustomEmoji
    }
