module Evergreen.V63.YouTube.VideoId exposing (..)

{-| A video the app plays, and the site it is on.
-}


{-| YouTube's and bilibili's ids are as in their addresses, such as "dQw4w9WgXcQ" and "BV1GJ411x7h7". Vimeo's is its number,
with "/" and its key behind for one that is only for those who have the link.
-}
type VideoId
    = YouTubeVideo String
    | VimeoVideo String
    | BilibiliVideo String
