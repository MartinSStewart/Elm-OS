module Evergreen.V63.YouTube.Bilibili exposing (..)

{-| bilibili without an account, asked as its website asks: a visitor's cookie first, then what a video is, then its
streams. A part of a list is a page number. Only a video's first part is played.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Evergreen.V63.YouTube.Api
import Evergreen.V63.YouTube.VideoId
import Hex
import Json.Decode


{-| What is known about a video before its streams.
-}
type alias Details =
    { title : String
    , channel : String
    , description : String
    , views : Int
    , seconds : Int
    , thumbnail : String
    , -- The number of its first part.
      part : Int
    }



-- LISTS
