module YouTube.ChannelId exposing (ChannelId, fromString, toString)

{-| A channel's id on YouTube, such as "UC...".
-}


type ChannelId
    = ChannelId String


fromString : String -> ChannelId
fromString =
    ChannelId


toString : ChannelId -> String
toString (ChannelId id) =
    id
