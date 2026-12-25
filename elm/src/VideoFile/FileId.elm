module VideoFile.FileId exposing (FileId, fromInt, fromLive)

{-| What a video is known by: a number worked out from its contents, or for one that
is being filmed (LiveVideo.elm) the number it got.
-}


type FileId
    = FileId Int
    | LiveId Int


fromInt : Int -> FileId
fromInt =
    FileId


fromLive : Int -> FileId
fromLive =
    LiveId
