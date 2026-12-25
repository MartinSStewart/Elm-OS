module Evergreen.V64.YouTube.Player exposing (..)

{-| Plays one video of YouTube, Vimeo or bilibili while it downloads (Streamed.elm): it asks for the addresses of the video's
streams, then for the start of the pictures' and of the sound's, and then for the pieces around the moment that plays.

It doesn't play on where a piece is missing: it waits until there are a few seconds again.

@docs Player, start, videoId, info, position, length, streamed, isPlaying, isWaiting, error, qualities, quality


# What it is told

@docs playOrPause, pause, goTo, setQuality, tryAgain, onFrame


# Downloading

@docs Wanted, fetch, gotAnswer


# Sound

@docs audio

-}

import Bytes exposing (Bytes)
import Bytes.Encode
import Duration
import Evergreen.V63.Audio
import Evergreen.V63.Effect
import Evergreen.V63.YouTube.Bilibili
import Evergreen.V63.YouTube.VideoId
import Evergreen.V63.YouTube.Vimeo
import Evergreen.V64.Streamed exposing (Streamed)
import Evergreen.V64.YouTube.Api
import Json.Decode
import LargeData exposing (LargeData)
import SeqDict exposing (SeqDict)
import Time


type Player
    = Player
        { id : Evergreen.V63.YouTube.VideoId.VideoId
        , info : Maybe Evergreen.V64.YouTube.Api.Info
        , -- What of `info` has come so far, for a site that takes more than one question to say it.
          asking : Asking
        , -- The addresses in `info` don't work any more, as they do only for some hours: new ones are needed.
          isStale : Bool
        , stage : Stage
        , -- The most lines the pictures should have, as the user chose.
          quality : Int
        , -- Where it is, in milliseconds, as of `playingSince` (when it last started to play), or for good if it isn't playing.
          position : Int
        , playingSince : Maybe Time.Posix
        , -- Play was pressed. It may still be waiting for a download.
          wantsToPlay : Bool
        , -- When the last frame was, which tells that the computer was off.
          lastFrame : Maybe Time.Posix
        , -- What was asked for and hasn't come yet, by the numbers of the requests.
          waitingFor : SeqDict Int Wanted
        , -- How many downloads failed since one didn't, and when to try the next.
          failures : Int
        , retryAt : Maybe Time.Posix
        , error : Maybe String
        }


{-| How far asking about the video has come.
-}
type Asking
    = AskedNothing
    | HasVimeoConfig Evergreen.V63.YouTube.Vimeo.Config
    | HasBilibiliVisitor String
    | HasBilibiliDetails Evergreen.V63.YouTube.Bilibili.Details


type Stage
    = -- The starts of the two streams, as they come.
      Starting { pictures : Maybe (LargeData Bytes), sound : Maybe (LargeData Bytes) }
    | Started Streamed


{-| Something to download.
-}
type Wanted
    = InfoWanted
    | StartWanted Evergreen.V64.Streamed.Track
    | PieceWanted Evergreen.V64.Streamed.Track Int


notStarted : Stage
notStarted =
    Starting { pictures = Nothing, sound = Nothing }



-- WHAT IT IS TOLD
-- DOWNLOADING
-- SOUND
