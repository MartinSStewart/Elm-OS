module AtChat.CustomEmoji exposing
    ( CustomEmojiData
    , CustomEmojiUrl(..)
    , EmojiName(..)
    , idToString
    )

import AtChat.Coord as Coord exposing (Coord)
import AtChat.CssPixels as CssPixels exposing (CssPixels)
import AtChat.FileStatus as FileStatus exposing (FileHash)
import AtChat.Id as Id exposing (CustomEmojiId, Id)
import AtChat.Sticker as Sticker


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


idToString : Id CustomEmojiId -> String
idToString id =
    "❓" ++ Sticker.toBase4 (Id.toInt id) ++ "\u{FEFF}"
