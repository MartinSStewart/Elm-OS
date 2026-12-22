module Evergreen.V56.PictureInfo exposing (..)

{-| What a picture file says about itself besides its pixels: its size, and what the camera or
program that made it wrote down (when, where, with what). From a JPEG's Exif segment
(<https://www.cipa.jp/std/documents/download_e.html?DC-008-Translation-2023-E>), a TIFF file in
miniature, a PNG's `eXIf` and text chunks (<https://www.w3.org/TR/png-3/#11textinfo>), and a
WebP's `EXIF` chunk (<https://www.rfc-editor.org/rfc/rfc9649>).

The files come from anywhere, so nothing in them is trusted: a value that is missing, points
outside the file or makes no sense is left out.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Dict exposing (Dict)
import Duration exposing (Duration)
import Length exposing (Length)


type Format
    = Jpeg
    | Png
    | WebP


{-| `width` and `height` are the file's own, in pixels, turned upright (see `Orientation`).
`taken` is the camera's clock, whatever time zone it was set to, like "2024-05-01 14:03:22".
-}
type alias Info =
    { format : Format
    , width : Int
    , height : Int
    , title : Maybe String
    , description : Maybe String
    , author : Maybe String
    , copyright : Maybe String
    , taken : Maybe String
    , camera : Maybe String
    , lens : Maybe String
    , software : Maybe String
    , exposure : Maybe Duration
    , fNumber : Maybe Float
    , iso : Maybe Int
    , focalLength : Maybe Length
    , location : Maybe Location
    }


{-| Where a picture was taken, in degrees: north and east are positive.
-}
type alias Location =
    { lat : Float
    , lon : Float
    , altitude : Maybe Length
    }



-- FILES
-- TIFF
