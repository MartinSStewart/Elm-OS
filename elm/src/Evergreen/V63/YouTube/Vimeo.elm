module Evergreen.V63.YouTube.Vimeo exposing (..)

{-| Vimeo without an account: its embedded player's page says what a video is and where the list of its streams is, and
channels and people have feeds of their newest videos. Searching needs an account, so there is none.

Some videos can't be played: those whose owner doesn't let other sites show them, and copy protected ones.

-}

import Date
import Evergreen.V63.YouTube.Api
import Evergreen.V63.YouTube.ChannelId
import Json.Decode
import SeqDict
import Time


{-| What the player's page says about a video.
-}
type alias Config =
    { title : String
    , channel : String
    , channelId : Maybe Evergreen.V63.YouTube.ChannelId.ChannelId
    , thumbnail : String
    , seconds : Int
    , -- Where the list of its streams is.
      playlist : String
    }



-- STREAMS
-- FEEDS
