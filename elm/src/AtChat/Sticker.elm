module AtChat.Sticker exposing
    ( StickerData
    , StickerUrl(..)
    , idToString
    , toBase4
    , toBase4Helper
    )

import AtChat.Coord as Coord exposing (Coord)
import AtChat.CssPixels as CssPixels exposing (CssPixels)
import AtChat.Discord as Discord exposing (StickerFormatType)
import AtChat.FileStatus as FileStatus exposing (FileHash)
import AtChat.Id as Id exposing (Id, StickerId)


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


idToString : Id StickerId -> String
idToString id =
    "\n" ++ toBase4 (Id.toInt id) ++ "\n\n"


toBase4 : Int -> String
toBase4 n =
    if n < 0 then
        "-" ++ toBase4 (abs n)

    else if n < 4 then
        toBase4Helper n

    else
        toBase4 (n // 4) ++ toBase4Helper (remainderBy 4 n)


toBase4Helper : Int -> String
toBase4Helper int =
    case int of
        0 ->
            "\u{200B}"

        1 ->
            "\u{200C}"

        2 ->
            "\u{200D}"

        _ ->
            "\u{2060}"
