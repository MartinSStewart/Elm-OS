module VideoFile exposing
    ( VideoFile, fromBytes, isVideoAddress, duration, size, audio, contents
    , live, isLive
    , inPieces, pieces, withPiece, withoutPieces, hasPiece
    , id, turns, colors, startingAt, picturesUntil, readyUntil, Picture
    )

{-| A video file (an MP4 with H.264 video) that is decoded as it plays. Show it with `Sprite.video`, at any moment of it,
and play its sound with `Audio.fromFile`.

`fromBytes` reads what is where in the file, once. Keep the VideoFile in the Model: its bytes are
LargeData, so they stay on the disk.

@docs VideoFile, fromBytes, isVideoAddress, duration, size, audio, contents


# Live

@docs live, isLive


# For Streamed.elm

@docs inPieces, pieces, withPiece, withoutPieces, hasPiece


# For VideoStream.elm and Sprite.elm

@docs id, turns, colors, startingAt, picturesUntil, readyUntil, Picture

-}

import Array exposing (Array)
import AudioFile exposing (AudioFile)
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import Duration exposing (Duration)
import LargeData exposing (LargeData)
import LiveVideo exposing (LiveVideo)
import Mp4
import VideoFile.FileId


type VideoFile
    = VideoFile
        { id : VideoFile.FileId.FileId
        , bytes : LargeData Bytes
        , track : Mp4.VideoTrack
        , audio : Maybe AudioFile
        }
      -- One that is played while it is downloaded (Streamed.elm), a piece of some seconds at a time. Its sound is a file of
      -- its own.
    | InPieces
        { id : VideoFile.FileId.FileId
        , track : Mp4.VideoTrack
        , pieces : Mp4.Pieces
        , -- Those that are there, by their number
          have : Dict Int Piece
        }
      -- One that is being filmed. Show it at its `duration`, which is its newest picture.
    | Live LiveVideo


type alias Piece =
    { bytes : LargeData Bytes, pictures : Array Mp4.Picture }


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
                                { id = VideoFile.FileId.fromInt (AudioFile.contentId bytes)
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
            String.split "?" url
                |> List.head
                |> Maybe.withDefault url
                |> String.split "#"
                |> List.head
                |> Maybe.withDefault ""
                |> String.toLower
    in
    List.any (\ending -> String.endsWith ending path) [ ".mp4", ".m4v", ".mov" ]


duration : VideoFile -> Duration
duration file =
    (looks file).duration


{-| What a video looks like, from its track in the MP4 file if it is from one.
-}
looks : VideoFile -> { duration : Duration, width : Int, height : Int, turns : Int, bt709 : Bool, fullRange : Bool }
looks videoFile =
    let
        ofTrack :
            Mp4.VideoTrack
            -> { duration : Duration, width : Int, height : Int, turns : Int, bt709 : Bool, fullRange : Bool }
        ofTrack track =
            { duration = track.duration
            , width = track.width
            , height = track.height
            , turns = track.turns
            , bt709 = track.bt709
            , fullRange = track.fullRange
            }
    in
    case videoFile of
        VideoFile file ->
            ofTrack file.track

        InPieces file ->
            ofTrack file.track

        Live video ->
            let
                own : { width : Int, height : Int }
                own =
                    LiveVideo.size video |> Maybe.withDefault { width = 0, height = 0 }
            in
            { duration = livePictureTime (LiveVideo.latest video)
            , width = own.width
            , height = own.height
            , turns = 0
            , bt709 = False
            , fullRange = False
            }


livePictureTime : Int -> Duration
livePictureTime number =
    Duration.milliseconds (toFloat number)


live : LiveVideo -> VideoFile
live =
    Live


{-| Whether it is being filmed: more pictures come all the time, to be shown at once.
-}
isLive : VideoFile -> Bool
isLive videoFile =
    case videoFile of
        VideoFile _ ->
            False

        InPieces _ ->
            False

        Live _ ->
            True


{-| Its width and height, the way up it is to be shown.
-}
size : VideoFile -> { width : Int, height : Int }
size file =
    let
        { width, height } =
            looks file
    in
    if modBy 2 (turns file) == 1 then
        { width = height, height = width }

    else
        { width = width, height = height }


{-| Its sound, if it has any.
-}
audio : VideoFile -> Maybe AudioFile
audio videoFile =
    case videoFile of
        VideoFile file ->
            file.audio

        InPieces _ ->
            Nothing

        Live _ ->
            Nothing


{-| A number worked out from the file, by which it is told apart from others.
-}
id : VideoFile -> VideoFile.FileId.FileId
id videoFile =
    case videoFile of
        VideoFile file ->
            file.id

        InPieces file ->
            file.id

        Live video ->
            VideoFile.FileId.fromLive (LiveVideo.number video)


{-| The MP4 file itself, to send it somewhere: Nothing for one that is played while it is downloaded.
-}
contents : VideoFile -> Maybe (LargeData Bytes)
contents videoFile =
    case videoFile of
        VideoFile file ->
            Just file.bytes

        InPieces _ ->
            Nothing

        Live _ ->
            Nothing


{-| How many quarter turns clockwise its pictures are to be shown with.
-}
turns : VideoFile -> Int
turns file =
    (looks file).turns


{-| Which numbers its colours are, as protocol::ShownVideo has it.
-}
colors : VideoFile -> { bt709 : Bool, fullRange : Bool }
colors file =
    { bt709 = (looks file).bt709, fullRange = (looks file).fullRange }



-- IN PIECES


{-| From the start of an MP4 file in fragments, up to the end of its index. None of the pieces are there yet.
-}
inPieces : LargeData Bytes -> Result String VideoFile
inPieces start =
    Mp4.videoInPieces start
        |> Result.map
            (\( track, all ) ->
                InPieces
                    { id = VideoFile.FileId.fromInt (AudioFile.contentId start)
                    , track = { track | duration = Mp4.lengthOf all }
                    , pieces = all
                    , have = Dict.empty
                    }
            )


{-| Where the pieces of the file are, by their number.
-}
pieces : VideoFile -> Array Mp4.Piece
pieces videoFile =
    case videoFile of
        VideoFile _ ->
            Array.empty

        InPieces file ->
            file.pieces.all

        Live _ ->
            Array.empty


withPiece : Int -> LargeData Bytes -> VideoFile -> VideoFile
withPiece number bytes videoFile =
    case videoFile of
        VideoFile _ ->
            videoFile

        InPieces file ->
            InPieces
                { file
                    | have =
                        Dict.insert
                            number
                            { bytes = bytes, pictures = Mp4.picturesIn file.pieces (LargeData.get bytes) }
                            file.have
                }

        Live _ ->
            videoFile


{-| Without the pieces this says True for.
-}
withoutPieces : (Int -> Bool) -> VideoFile -> VideoFile
withoutPieces isGone videoFile =
    case videoFile of
        VideoFile _ ->
            videoFile

        InPieces file ->
            InPieces { file | have = Dict.filter (\number _ -> not (isGone number)) file.have }

        Live _ ->
            videoFile


hasPiece : Int -> VideoFile -> Bool
hasPiece number videoFile =
    case videoFile of
        VideoFile _ ->
            True

        InPieces file ->
            Dict.member number file.have

        Live _ ->
            True


{-| The numbers of the pictures in a piece start at its own number times this.
-}
picturesPerPiece : Int
picturesPerPiece =
    1000000


{-| Up to when the pictures from this moment on are there; Nothing when all of the video is.
-}
readyUntil : Duration -> VideoFile -> Maybe Duration
readyUntil time videoFile =
    case videoFile of
        VideoFile _ ->
            Nothing

        InPieces file ->
            Just (Mp4.readyUntil time file.pieces (\number -> Dict.member number file.have))

        Live _ ->
            Nothing


{-| A compressed picture, for the decoder.
-}
type alias Picture =
    { time : Duration, data : Bytes }


{-| The number of the picture to start decoding at to show this moment.
-}
startingAt : Duration -> VideoFile -> Int
startingAt time videoFile =
    case videoFile of
        VideoFile file ->
            Mp4.keyPictureAt time file.track

        InPieces file ->
            let
                number : Int
                number =
                    Mp4.pieceAt time file.pieces

                isBefore : Mp4.Picture -> Bool
                isBefore picture =
                    Duration.inMilliseconds picture.time <= Duration.inMilliseconds time

                -- The last picture that can be decoded on its own and isn't after the time.
                key : Array Mp4.Picture -> Int
                key pictures =
                    Array.toIndexedList pictures
                        |> List.filter (\( index, picture ) -> picture.key == index && isBefore picture)
                        |> List.map Tuple.first
                        |> List.maximum
                        |> Maybe.withDefault 0
            in
            number
                * picturesPerPiece
                + (Dict.get number file.have |> Maybe.map (\piece -> key piece.pictures) |> Maybe.withDefault 0)

        Live video ->
            LiveVideo.start video


{-| The pictures from this number on up to a moment, in the order they are to be decoded in, and the number of the
one after them. Of a video in pieces, only those before the first piece that isn't there. Of a live one, all that have come.
-}
picturesUntil : Duration -> Int -> VideoFile -> ( Int, List Picture )
picturesUntil until first videoFile =
    let
        isUntil : Mp4.Picture -> Bool
        isUntil found =
            Duration.inMilliseconds found.time <= Duration.inMilliseconds until

        picture : Mp4.VideoTrack -> Bool -> LargeData Bytes -> Mp4.Picture -> Picture
        picture track isKey bytes found =
            { time = found.time
            , data = withStartCodes track isKey (LargeData.slice found.offset (found.offset + found.size) bytes)
            }
    in
    case videoFile of
        VideoFile file ->
            let
                go : Int -> List Picture -> ( Int, List Picture )
                go index done =
                    case Mp4.pictureAt index file.track.table of
                        Just found ->
                            if index < file.track.pictureCount && isUntil found then
                                go (index + 1) (picture file.track (found.key == index) file.bytes found :: done)

                            else
                                ( index, List.reverse done )

                        Nothing ->
                            ( index, List.reverse done )
            in
            go first []

        InPieces file ->
            let
                go : Int -> Int -> List Picture -> ( Int, List Picture )
                go stepsLeft index done =
                    if stepsLeft <= 0 then
                        ( index, List.reverse done )

                    else
                        case Dict.get (index // picturesPerPiece) file.have of
                            Just piece ->
                                case Array.get (modBy picturesPerPiece index) piece.pictures of
                                    Just found ->
                                        if isUntil found then
                                            go
                                                (stepsLeft - 1)
                                                (index + 1)
                                                (picture
                                                    file.track
                                                    (found.key == modBy picturesPerPiece index)
                                                    piece.bytes
                                                    found
                                                    :: done
                                                )

                                        else
                                            ( index, List.reverse done )

                                    Nothing ->
                                        go (stepsLeft - 1) ((index // picturesPerPiece + 1) * picturesPerPiece) done

                            Nothing ->
                                ( index, List.reverse done )
            in
            go (picturesPerPiece * Dict.size file.have + 1) first []

        Live video ->
            ( LiveVideo.latest video + 1
            , LiveVideo.picturesFrom first video
                |> List.map (\{ number, data } -> { time = livePictureTime number, data = data })
            )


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

        step :
            ( Int, List Bytes.Encode.Encoder )
            -> Bytes.Decode.Decoder (Bytes.Decode.Step ( Int, List Bytes.Encode.Encoder ) (List Bytes.Encode.Encoder))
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
