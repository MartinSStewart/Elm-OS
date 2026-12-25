module Evergreen.V63.YouTube.ChannelId exposing (..)

{-| A channel that can be followed, and the site it is on.
-}


{-| Vimeo's is what comes after vimeo.com/ in its address: "someone" or "channels/staffpicks". bilibili's can't be listed
without an account, so there are none.
-}
type ChannelId
    = YouTubeChannel String
    | VimeoChannel String
