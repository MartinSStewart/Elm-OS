module Evergreen.V64.VideoFile.FileId exposing (..)

{-| What a video is known by: a number worked out from its contents, or for one that
is being filmed (LiveVideo.elm) the number it got.
-}


type FileId
    = FileId Int
    | LiveId Int
