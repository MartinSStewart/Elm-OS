module Evergreen.V62.YouTube.Subtitles exposing (..)

{-| A video's subtitles. They are what YouTube's website shows as the video's transcript: English ones if there are any, or else
those YouTube shows by default, which can be ones it made itself from the sound.

A transcript says when each paragraph starts, but not when it ends.

-}

import Bytes.Encode
import Evergreen.V61.YouTube.Api
import Json.Decode
import Json.Encode


{-| A text and when it is said, in milliseconds from the video's start.
-}
type alias Subtitle =
    { from : Int, until : Int, text : String }
