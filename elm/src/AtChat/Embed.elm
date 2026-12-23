module AtChat.Embed exposing
    ( Embed(..)
    , EmbedData
    , EmbedImageData
    , EmbedImageFormat(..)
    , empty
    )

import AtChat.Coord as Coord exposing (Coord)
import AtChat.CssPixels as CssPixels exposing (CssPixels)
import AtChat.Effect.Time as Time


type Embed
    = EmbedLoading
    | EmbedLoaded EmbedData


empty : EmbedData
empty =
    { title = Nothing
    , image = Nothing
    , description = Nothing
    , createdAt = Nothing
    }


type alias EmbedData =
    { title : Maybe String
    , image : Maybe EmbedImageData
    , description : Maybe String
    , createdAt : Maybe Time.Posix
    }


type alias EmbedImageData =
    { url : String
    , imageSize : Coord CssPixels
    , format : Maybe EmbedImageFormat
    }


type EmbedImageFormat
    = Png
    | Jpeg
    | Gif
    | WebP
    | Pnm
    | Tiff
    | Tga
    | Dds
    | Bmp
    | Ico
    | Hdr
    | OpenExr
    | Farbfeld
    | Avif
    | Qoi
