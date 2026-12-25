module VideoFile.FileId exposing (FileId, fromInt, toInt)

{-| What a video is known by: worked out from its contents.
-}


type FileId
    = FileId Int


fromInt : Int -> FileId
fromInt =
    FileId


toInt : FileId -> Int
toInt (FileId id) =
    id
