module Evergreen.V61.YouTube.Player exposing (..)

{-| Plays one YouTube video while it downloads (Streamed.elm): it asks for the addresses of the video's streams, then for the
start of the pictures' and of the sound's, and then for the pieces around the moment that plays.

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
import Duration
import Evergreen.V56.Effect
import Evergreen.V61.Audio
import Evergreen.V61.Streamed exposing (Streamed)
import Evergreen.V61.YouTube.Api
import Json.Decode
import LargeData exposing (LargeData)
import SeqDict exposing (SeqDict)
import Time


type Player
    = Player
        { id : String
        , info : Maybe Evergreen.V61.YouTube.Api.Info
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


type Stage
    = -- The starts of the two streams, as they come.
      Starting { pictures : Maybe (LargeData Bytes), sound : Maybe (LargeData Bytes) }
    | Started Streamed


{-| Something to download.
-}
type Wanted
    = InfoWanted
    | StartWanted Evergreen.V61.Streamed.Track
    | PieceWanted Evergreen.V61.Streamed.Track Int



-- WHAT IT IS TOLD
-- DOWNLOADING
-- SOUND
