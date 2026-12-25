module Evergreen.V63.Streamed exposing (..)

{-| A video that is played while it is downloaded, as streaming services have them: an MP4 file with the pictures and one
with the sound, each in pieces of some seconds. It says which pieces to download for the moment that plays, and
drops those that aren't near it any more, so a long video takes no more room than a short one.

Show it with `Sprite.video` and play its sound with `Audio.fromFile`, both from the same moment, as far as `readyUntil`: what isn't there
yet has no picture and is silent, so wait there.

@docs Streamed, fromStarts, video, sound, duration


# Downloading

@docs Track, Request, needed, gotPiece
@docs readyUntil

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Duration exposing (Duration)
import Evergreen.V61.Mp4
import Evergreen.V63.AudioFile exposing (AudioFile)
import Evergreen.V63.VideoFile exposing (VideoFile)
import LargeData exposing (LargeData)


type Streamed
    = Streamed { video : VideoFile, sound : AudioFile }


type Track
    = Pictures
    | Sound
