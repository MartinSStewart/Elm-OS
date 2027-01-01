module Evergreen.V73.YouTube.Api exposing (..)

{-| What the app shows of a site's videos, and YouTube without an account: the requests, and the decoding of the answers into what the app shows.

There is no public API for this without a key, so these are the ones that YouTube's own website and apps use ("InnerTube"),
as FreeTube, NewPipe and yt-dlp do. They change now and then: if videos stop playing, look at what the first entries that work without
a "PO token" and without a "JS player" are in yt-dlp's list of clients (yt_dlp/extractor/youtube/\_base.py, public domain), and change
`streamsClient` to one of them.

Pages are asked for as the website. Streams are asked for as an app of YouTube's for which the addresses come ready to use: those
the website gets have to go through a program in its JavaScript first, which can't run here. That app is also only given H.264 and AAC,
which are what Elm OS plays.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Date
import Evergreen.V63.Effect
import Evergreen.V73.YouTube.Types
import Json.Decode
import Json.Encode
import SeqDict exposing (SeqDict)


type alias Video =
    { id : Evergreen.V73.YouTube.Types.VideoId
    , title : String
    , channel : String
    , channelId : Maybe Evergreen.V73.YouTube.Types.ChannelId
    , -- The address of its picture; empty if it isn't known.
      thumbnail : String
    , -- As YouTube writes them: "10:35", "23M views". Empty when it isn't said.
      length : String
    , views : String
    , age : Age
    , -- One of YouTube's Shorts. Other sites have none.
      isShort : Bool
    }


{-| YouTube says "3 weeks ago" in lists, and the time (in seconds) in feeds.
-}
type Age
    = Ago String
    | At Int


type alias Channel =
    { id : Evergreen.V73.YouTube.Types.ChannelId
    , name : String
    , -- How many subscribers it has, or a description.
      about : String
    , -- The address of its picture; empty if that isn't known, as for Vimeo's channels.
      avatar : String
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
    , channelId : Maybe Evergreen.V73.YouTube.Types.ChannelId
    , thumbnail : String
    , description : String
    , views : Int
    , seconds : Int
    , formats : List Format
    , sound : Format
    }


{-| A stream: an MP4 file in fragments, with only pictures or only sound (Streamed.elm). `lines` is what a quality is
named after (1080 for 1080p): the height, or the width of a video that is taller than wide. It is 0 for sound.
-}
type alias Format =
    { lines : Int, framesPerSecond : Int, source : Source }


{-| Where a stream's parts come from.

`OneFile` is one address, of which any range of bytes can be asked for. `start` is how many bytes there are up to the end
of its index.

`Segmented` is how Vimeo has it: what is before the index comes with the answer about the video (in base64), and the index
and each piece have addresses of their own, the pieces' by the number of their first byte.

-}
type Source
    = OneFile { url : String, headers : List ( String, String ), start : Int }
    | Segmented { before : String, index : String, pieces : SeqDict Int String }



-- REQUESTS
-- ADDRESSES
-- PAGES
-- A VIDEO
-- FEEDS
