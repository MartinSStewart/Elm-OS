module Evergreen.V61.YouTube.Api exposing (..)

{-| YouTube without an account: the requests, and the decoding of the answers into what the app shows.

There is no public API for this without a key, so these are the ones that YouTube's own website and apps use ("InnerTube"),
as FreeTube, NewPipe and yt-dlp do. They change now and then: if videos stop playing, look at what the first entries that work without
a "PO token" and without a "JS player" are in yt-dlp's list of clients (yt_dlp/extractor/youtube/\_base.py, public domain), and change
`streamsClient` to one of them.

Pages are asked for as the website. Streams are asked for as an app of YouTube's for which the addresses come ready to use: those
the website gets have to go through a program in its JavaScript first, which can't run here. That app is also only given H.264 and AAC,
which are what Elm OS plays.

-}

import Bytes exposing (Bytes)
import Bytes.Encode
import Date
import Evergreen.V56.Effect
import Json.Decode
import Json.Encode


type alias Video =
    { id : String
    , title : String
    , channel : String
    , channelId : Maybe String
    , -- As YouTube writes them: "10:35", "23M views". Empty when it isn't said.
      length : String
    , views : String
    , age : Age
    }


{-| YouTube says "3 weeks ago" in lists, and the time (in seconds) in feeds.
-}
type Age
    = Ago String
    | At Int


type alias Channel =
    { id : String
    , name : String
    , -- How many subscribers it has, or a description.
      about : String
    }


{-| What a page lists.
-}
type Item
    = VideoItem Video
    | ChannelItem Channel


{-| What there is to know about a video to play it. `formats` have the biggest pictures first.
-}
type alias Info =
    { title : String
    , channel : String
    , channelId : String
    , description : String
    , views : Int
    , seconds : Int
    , formats : List Format
    , sound : Format
    }


{-| A stream: an MP4 file in fragments, with only pictures or only sound (Streamed.elm). `start` is how many bytes there are up to
the end of its index. `lines` is what YouTube names a quality after (1080 for 1080p): the height, or the width of a video
that is taller than wide. It is 0 for sound.
-}
type alias Format =
    { lines : Int, framesPerSecond : Int, url : String, start : Int }



-- REQUESTS
-- ADDRESSES
-- PAGES
-- A VIDEO
-- FEEDS
