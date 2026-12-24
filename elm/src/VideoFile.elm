module VideoFile exposing
    ( VideoFile, fromBytes, isVideoAddress, duration, size, audio, contents
    , id, turns, colors, startingAt, picturesUntil, Picture
    )

{-| A video file (an MP4 with H.264 video) that is decoded as it plays. Show it with `Sprite.video`, at any moment of it,
and play its sound with `Audio.fromFile`.

`fromBytes` reads what is where in the file, once. Keep the VideoFile in the Model: its bytes are
LargeData, so they stay on the disk.

@docs VideoFile, fromBytes, isVideoAddress, duration, size, audio, contents


# For VideoStream.elm and Sprite.elm

@docs id, turns, colors, startingAt, picturesUntil, Picture

-}

import AudioFile exposing (AudioFile)
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Duration exposing (Duration)
import LargeData exposing (LargeData)
import Mp4


type VideoFile
    = VideoFile
        { id : Int
        , bytes : LargeData Bytes
        , track : Mp4.VideoTrack
        , audio : Maybe AudioFile
        }


{-| Checks a video file. The error says what is wrong with it, as in "it isn't an MP4 file". One whose sound can't
be played is a video without sound.
-}
fromBytes : LargeData Bytes -> Result String VideoFile
fromBytes bytes =
    Mp4.tracks bytes
        |> Result.andThen
            (\tracks ->
                case tracks.video of
                    Just (Ok track) ->
                        Ok
                            (VideoFile
                                { id = AudioFile.contentId bytes
                                , bytes = bytes
                                , track = track
                                , audio =
                                    tracks.audio
                                        |> Maybe.andThen Result.toMaybe
                                        |> Maybe.andThen (\sound -> AudioFile.fromTrack bytes sound |> Result.toMaybe)
                                }
                            )

                    Just (Err error) ->
                        Err error

                    Nothing ->
                        Err "it has no video"
            )


{-| Whether what is at an address is a video, from how it ends.
-}
isVideoAddress : String -> Bool
isVideoAddress url =
    let
        path : String
        path =
            String.split "?" url |> List.head |> Maybe.withDefault url |> String.split "#" |> List.head |> Maybe.withDefault "" |> String.toLower
    in
    List.any (\ending -> String.endsWith ending path) [ ".mp4", ".m4v", ".mov" ]


duration : VideoFile -> Duration
duration (VideoFile file) =
    file.track.duration


{-| Its width and height, the way up it is to be shown.
-}
size : VideoFile -> { width : Int, height : Int }
size (VideoFile file) =
    if modBy 2 file.track.turns == 1 then
        { width = file.track.height, height = file.track.width }

    else
        { width = file.track.width, height = file.track.height }


{-| Its sound, if it has any.
-}
audio : VideoFile -> Maybe AudioFile
audio (VideoFile file) =
    file.audio


{-| A number worked out from the file, by which it is told apart from others.
-}
id : VideoFile -> Int
id (VideoFile file) =
    file.id


{-| The MP4 file itself: to send it somewhere.
-}
contents : VideoFile -> LargeData Bytes
contents (VideoFile file) =
    file.bytes


{-| How many quarter turns clockwise its pictures are to be shown with.
-}
turns : VideoFile -> Int
turns (VideoFile file) =
    file.track.turns


{-| Which numbers its colours are, as protocol::ShownVideo has it.
-}
colors : VideoFile -> { bt709 : Bool, fullRange : Bool }
colors (VideoFile file) =
    { bt709 = file.track.bt709, fullRange = file.track.fullRange }


{-| A compressed picture, for the decoder.
-}
type alias Picture =
    { time : Duration, data : Bytes }


{-| The number of the picture to start decoding at to show this moment.
-}
startingAt : Duration -> VideoFile -> Int
startingAt time (VideoFile file) =
    Mp4.keyPictureAt time file.track


{-| The pictures from this number on up to a moment, in the order they are to be decoded in, and the number of the
one after them.
-}
picturesUntil : Duration -> Int -> VideoFile -> ( Int, List Picture )
picturesUntil until first (VideoFile file) =
    let
        go : Int -> List Picture -> ( Int, List Picture )
        go index done =
            case Mp4.pictureAt index file.track.table of
                Just found ->
                    if index < file.track.pictureCount && Duration.inMilliseconds found.time <= Duration.inMilliseconds until then
                        go (index + 1)
                            ({ time = found.time, data = withStartCodes file.track (found.key == index) (LargeData.slice found.offset (found.offset + found.size) file.bytes) } :: done)

                    else
                        ( index, List.reverse done )

                Nothing ->
                    ( index, List.reverse done )
    in
    go first []


{-| A picture's parts have their lengths in front of them in the file, and the decoder wants start codes there.
One that can be decoded on its own gets what is needed for that in front.
-}
withStartCodes : Mp4.VideoTrack -> Bool -> Bytes -> Bytes
withStartCodes track isKey bytes =
    let
        length : Bytes.Decode.Decoder Int
        length =
            case track.lengthSize of
                1 ->
                    Bytes.Decode.unsignedInt8

                2 ->
                    Bytes.Decode.unsignedInt16 Bytes.BE

                _ ->
                    Bytes.Decode.unsignedInt32 Bytes.BE

        step : ( Int, List Bytes.Encode.Encoder ) -> Bytes.Decode.Decoder (Bytes.Decode.Step ( Int, List Bytes.Encode.Encoder ) (List Bytes.Encode.Encoder))
        step ( left, done ) =
            if left <= track.lengthSize then
                Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse done))

            else
                length
                    |> Bytes.Decode.andThen (\count -> Bytes.Decode.bytes (clamp 0 (left - track.lengthSize) count))
                    |> Bytes.Decode.map
                        (\part ->
                            Bytes.Decode.Loop
                                ( left - track.lengthSize - Bytes.width part
                                , Bytes.Encode.bytes part :: Bytes.Encode.unsignedInt32 Bytes.BE 1 :: done
                                )
                        )

        start : List Bytes.Encode.Encoder
        start =
            if isKey then
                [ Bytes.Encode.bytes track.parameterSets ]

            else
                []
    in
    Bytes.Decode.decode (Bytes.Decode.loop ( Bytes.width bytes, [] ) step) bytes
        |> Maybe.withDefault []
        |> (\parts -> Bytes.Encode.encode (Bytes.Encode.sequence (start ++ parts)))
