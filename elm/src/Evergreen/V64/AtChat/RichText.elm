module Evergreen.V64.AtChat.RichText exposing (..)

import Char
import Dict exposing (Dict)
import Evergreen.V59.AtChat.Effect.Time as Time
import Evergreen.V59.AtChat.Id as Id exposing (ChannelMessageId, CustomEmojiId, Id, StickerId)
import Evergreen.V59.AtChat.PersonName as PersonName exposing (PersonName)
import Evergreen.V59.AtChat.TimeInMinutes as TimeInMinutes exposing (TimeInMinutes)
import Evergreen.V59.AtChat.Url as Url exposing (Protocol(..), Url)
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V59.NonemptyString exposing (NonemptyString(..))
import Evergreen.V64.AtChat.CustomEmoji as CustomEmoji
import Evergreen.V64.AtChat.FileStatus as FileStatus exposing (FileId)
import Evergreen.V64.AtChat.Id as Id
import Evergreen.V64.AtChat.Sticker as Sticker
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Set


type RichText userId channelId
    = UserMention userId
    | ChannelMention channelId (Maybe (Id ChannelMessageId))
    | NormalText Char String
    | Bold (Nonempty (RichText userId channelId))
    | Italic (Nonempty (RichText userId channelId))
    | Underline (Nonempty (RichText userId channelId))
    | Strikethrough (Nonempty (RichText userId channelId))
    | Spoiler (Nonempty (RichText userId channelId))
    | BlockQuote HasLeadingLineBreak (List (RichText userId channelId))
    | Heading HeadingLevel HasLeadingLineBreak (Nonempty (RichText userId channelId))
    | Hyperlink Url
    | MarkdownLink NonemptyString Url
    | InlineCode Char String
    | CodeBlock Language String
    | AttachedFile (Id FileId)
    | EscapedChar EscapedChar
    | Sticker (Id StickerId)
    | CustomEmoji (Id CustomEmojiId)
    | BulletPoint HasLeadingLineBreak (Nonempty (List (RichText userId channelId)))
    | Timestamp TimeInMinutes


type HasLeadingLineBreak
    = HasLeadingLineBreak
    | NoLeadingLineBreak


type HeadingLevel
    = H1
    | H2
    | H3
    | Small


type EscapedChar
    = EscapedSquareBracket
    | EscapedBackslash
    | EscapedBacktick
    | EscapedAtSymbol
    | EscapedBold
    | EscapedItalic
      -- We don't include EscapedUnderline because it has the same start character as EscapedItalic
    | EscapedStrikethrough
    | EscapedSpoilered


type Language
    = Language NonemptyString
    | NoLanguage


{-| OpaqueVariants
-}
type Domain
    = Domain String
