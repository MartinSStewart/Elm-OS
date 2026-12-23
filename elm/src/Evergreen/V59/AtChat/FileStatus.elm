module Evergreen.V59.AtChat.FileStatus exposing (..)

import Bytes exposing (Bytes)
import Duration exposing (Duration)
import Evergreen.V59.AtChat.CssPixels as CssPixels exposing (CssPixels)
import Evergreen.V59.AtChat.Effect.Http as Http
import Evergreen.V59.AtChat.Effect.Time as Time
import Evergreen.V59.AtChat.FileName as FileName exposing (FileName)
import Evergreen.V59.AtChat.SafeFloat as SafeFloat exposing (SafeFloat)
import Evergreen.V59.Coord exposing (Coord)
import Quantity exposing (Quantity)


type alias FileData =
    { fileName : FileName
    , fileSize : Int
    , metadata : Maybe FileMetadata
    , contentType : ContentType
    , fileHash : FileHash
    , isEncrypted : IsEncrypted
    }


type FileMetadata
    = FileMetadata_Image ImageMetadata
    | FileMetadata_Video VideoMetadata


type alias BackendFileData =
    { fileSize : Int, imageSize : Maybe (Coord CssPixels) }


{-| A file that is part of a message. Most are stored on the server, but one too large for
that stays on the device it was attached from and is sent straight from there to whoever
downloads it, passing through the server without being kept.
-}
type Attachment
    = Stored FileData
    | PeerToPeer PeerToPeerFile


type alias PeerToPeerFile =
    { fileName : FileName
    , fileSize : Int
    , contentType : ContentType
    , peerToPeerId : PeerToPeerId
    }


{-| OpaqueVariants. Tells apart the files one user is sharing. It is only unique among that user's files.
-}
type PeerToPeerId
    = PeerToPeerId String


type FileStatus
    = FileUploading FileName { sent : Int, size : Int } ContentType IsEncrypted
    | FileUploaded FileData
    | FilePeerToPeer PeerToPeerFile
    | FileError FileName Int ContentType Http.Error IsEncrypted


type IsEncrypted
    = IsNotEncrypted
    | IsEncrypted AesPrivateKey EncryptedThumbnail


{-| Encrypted thumbnails can either be webp or jpeg (jpeg is a fallback because Safari can't create webp)
-}
type EncryptedThumbnail
    = NoEncryptedThumbnail
    | HasEncryptedThumbnail


{-| OpaqueVariants
-}
type AesPrivateKey
    = AesPrivateKey Bytes


{-| OpaqueVariants
-}
type FileId
    = FileId Never


{-| OpaqueVariants
-}
type FileHash
    = FileHash String


{-| OpaqueVariants
-}
type ContentType
    = ContentType Int


type alias ImageMetadata =
    { imageSize : Coord CssPixels
    , orientation : Maybe Orientation
    , gpsLocation : Maybe Location
    , cameraOwner : Maybe String
    , exposureTime : Maybe ExposureTime
    , fNumber : Maybe SafeFloat
    , focalLength : Maybe SafeFloat
    , isoSpeedRating : Maybe Int
    , make : Maybe String
    , model : Maybe String
    , software : Maybe String
    , userComment : Maybe String
    }


type alias VideoMetadata =
    { -- The size the video is displayed at, with any rotation already applied.
      videoSize : Coord CssPixels
    , createdAt : Maybe Time.Posix
    , orientation : Orientation
    , codec : Maybe String
    , title : Maybe String
    , gpsLocation : Maybe Location
    , duration : Maybe Duration
    }


type Orientation
    = NoChange
    | Rotation90
    | Rotation180
    | Rotation270
    | Mirrored
    | MirroredRotation90
    | MirroredRotation180
    | MirroredRotation270


type alias Location =
    { lat : SafeFloat, lon : SafeFloat }


type alias ExposureTime =
    { numerator : Int, denominator : Int }
