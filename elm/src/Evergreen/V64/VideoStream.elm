module Evergreen.V64.VideoStream exposing (..)

{-| The videos on the screen (`Sprite.video`). Each frame, `place` works out which ones it shows and
where each is, and sends the host the compressed pictures that are needed next, about a second ahead, so that they are
decoded in time (host/init/src/video.rs). Those of a live video are sent as they come.

Like ImageCache, it is never saved (tools/wire saves it as `noStreams`): the host forgets a program's videos when it
ends, and starting afresh sends each from where it is.

-}

import Duration exposing (Duration)
import Evergreen.V63.Effect
import Evergreen.V64.Sprite
import Evergreen.V64.VideoFile exposing (VideoFile)
import Evergreen.V64.VideoFile.FileId


type VideoStreams
    = VideoStreams
        { streams : List Stream
        , -- The numbers of videos so far, so that a new one gets another.
          count : Int
        }


type alias Stream =
    { -- The host's number for it
      number : Int
    , file : Evergreen.V64.VideoFile.FileId.FileId
    , -- What the last frame showed
      time : Duration
    , -- The number of the picture to send next
      next : Int
    , -- Up to when pictures have been sent
      sent : Duration
    }


noStreams : VideoStreams
noStreams =
    VideoStreams { streams = [], count = 0 }
