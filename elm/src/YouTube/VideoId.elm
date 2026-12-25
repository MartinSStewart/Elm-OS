module YouTube.VideoId exposing (VideoId, fromString, toString)

{-| A video's id on YouTube, such as "dQw4w9WgXcQ".
-}


type VideoId
    = VideoId String


fromString : String -> VideoId
fromString =
    VideoId


toString : VideoId -> String
toString (VideoId id) =
    id
