module Streamed exposing
    ( Streamed, fromStarts, video, sound, duration
    , Track(..), Request, needed, gotPiece
    , readyUntil
    )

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
import AudioFile exposing (AudioFile)
import Bytes exposing (Bytes)
import Duration exposing (Duration)
import LargeData exposing (LargeData)
import Mp4
import VideoFile exposing (VideoFile)


type Streamed
    = Streamed { video : VideoFile, sound : AudioFile }


type Track
    = Pictures
    | Sound


{-| A piece to download: the bytes from `from` to `to` of the track's file, both included.
-}
type alias Request =
    { track : Track, piece : Int, from : Int, to : Int }


{-| From the starts of the two files, each up to the end of its index. The error says what is wrong, as in "it has no pictures".
-}
fromStarts : { video : LargeData Bytes, sound : LargeData Bytes } -> Result String Streamed
fromStarts starts =
    Result.map2 (\videoFile audioFile -> Streamed { video = videoFile, sound = audioFile })
        (VideoFile.inPieces starts.video)
        (AudioFile.inPieces starts.sound)


video : Streamed -> VideoFile
video (Streamed streamed) =
    streamed.video


sound : Streamed -> AudioFile
sound (Streamed streamed) =
    streamed.sound


duration : Streamed -> Duration
duration streamed =
    VideoFile.duration (video streamed)


{-| How far ahead of the moment that plays pieces are downloaded, and how far behind it they are kept, for going back a
little.
-}
ahead : Duration
ahead =
    Duration.seconds 40


behind : Duration
behind =
    Duration.seconds 30


{-| The pieces to download now that this moment plays, the ones needed soonest first.
-}
needed : Duration -> Streamed -> List Request
needed time (Streamed streamed) =
    let
        missing : Track -> Array Mp4.Piece -> (Int -> Bool) -> List ( Float, Request )
        missing track pieces isThere =
            Array.toIndexedList pieces
                |> List.filter
                    (\( number, piece ) ->
                        (Duration.inSeconds piece.to > Duration.inSeconds time)
                            && (Duration.inSeconds piece.from < Duration.inSeconds time + Duration.inSeconds ahead)
                            && not (isThere number)
                    )
                |> List.map
                    (\( number, piece ) ->
                        ( Duration.inSeconds piece.from
                        , { track = track, piece = number, from = piece.offset, to = piece.offset + piece.size - 1 }
                        )
                    )
    in
    missing Sound (AudioFile.pieces streamed.sound) (\number -> AudioFile.hasPiece number streamed.sound)
        ++ missing Pictures (VideoFile.pieces streamed.video) (\number -> VideoFile.hasPiece number streamed.video)
        |> List.sortBy Tuple.first
        |> List.map Tuple.second


{-| A piece came while this moment plays. Those far from it go.
-}
gotPiece : Duration -> Track -> Int -> LargeData Bytes -> Streamed -> Streamed
gotPiece time track number bytes (Streamed streamed) =
    let
        isFar : Array Mp4.Piece -> Int -> Bool
        isFar pieces index =
            case Array.get index pieces of
                Just piece ->
                    (Duration.inSeconds piece.to < Duration.inSeconds time - Duration.inSeconds behind)
                        || (Duration.inSeconds piece.from > Duration.inSeconds time + 2 * Duration.inSeconds ahead)

                Nothing ->
                    True
    in
    case track of
        Pictures ->
            Streamed
                { streamed
                    | video =
                        VideoFile.withPiece number bytes streamed.video
                            |> VideoFile.withoutPieces (isFar (VideoFile.pieces streamed.video))
                }

        Sound ->
            Streamed
                { streamed
                    | sound =
                        AudioFile.withPiece number bytes streamed.sound
                            |> AudioFile.withoutPieces (isFar (AudioFile.pieces streamed.sound))
                }


{-| Up to when it can be played from this moment on without a stop. The end of the sound isn't waited for: it can be
a little shorter than the pictures.
-}
readyUntil : Duration -> Streamed -> Duration
readyUntil time (Streamed streamed) =
    let
        pictures : Duration
        pictures =
            VideoFile.readyUntil time streamed.video |> Maybe.withDefault (VideoFile.duration streamed.video)

        soundReady : Duration
        soundReady =
            AudioFile.readyUntil time streamed.sound
    in
    if Duration.inMilliseconds soundReady >= Duration.inMilliseconds (AudioFile.duration streamed.sound) - 100 then
        pictures

    else
        Duration.milliseconds (min (Duration.inMilliseconds pictures) (Duration.inMilliseconds soundReady))
