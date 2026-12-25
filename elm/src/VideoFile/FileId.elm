module VideoFile.FileId exposing (FileId, fromInt)

{-| What a video is known by: worked out from its contents.
-}


type FileId
    = FileId Int


fromInt : Int -> FileId
fromInt =
    FileId
