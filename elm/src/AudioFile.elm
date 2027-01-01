module AudioFile exposing
    ( AudioFile, isSoundFile, fileEndings, withoutEnding, fromBytes, fromTrack, duration, contents
    , Tags, tags
    , inPieces, pieces, withPiece, withoutPieces, hasPiece, readyUntil
    , contentId, id, sampleRate, channels, sampleCount, encode, decode
    , Decoder, blockAt, decoderAt, nextBlock
    )

{-| A sound file, such as an MP3, that is decoded as it plays (Audio.fromFile) rather than
all at once: a song's samples take ten times the memory of its file.

`fromBytes` checks the file, once, and finds out how long it is and where to start reading
to play it from any moment. Keep the AudioFile in the Model: its bytes are LargeData, so
they stay on the disk.

@docs AudioFile, isSoundFile, fileEndings, withoutEnding, fromBytes, fromTrack, duration, contents
@docs Tags, tags


# For Streamed.elm

@docs inPieces, pieces, withPiece, withoutPieces, hasPiece, readyUntil


# For Audio.elm and the audio process

@docs contentId, id, sampleRate, channels, sampleCount, encode, decode


# Decoding

A file is decoded in blocks (its frames), each a number of samples of every channel.

@docs Decoder, blockAt, decoderAt, nextBlock

-}

import Aac
import Array exposing (Array)
import Audio.SourceId
import ByteWords
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import Duration exposing (Duration)
import ElmDoom.Audio.Music
import FlatArray exposing (FlatArray)
import LargeData exposing (LargeData)
import Mp3
import Mp4
import Ogg
import Postcard
import Vorbis
import Wire
import Xm


{-| A sound file that has been checked.
-}
type AudioFile
    = AudioFile
        { id : Audio.SourceId.SourceId
        , bytes : LargeData Bytes
        , format : Format
        }


type Format
    = Mp3Format Mp3.Info
    | AacFormat AacTrack
    | OggFormat Vorbis.Info
    | XmFormat Xm.Info
    | DoomFormat ElmDoom.Audio.Music.Info
    | AacPiecesFormat AacPieces


{-| The AAC sound of an MP4 file.
-}
type alias AacTrack =
    { info : Aac.Info
    , -- As `Mp3.Info`'s: the samples to leave out at the start, and how many there are after them.
      skip : Int
    , samples : Int
    , frames : Int
    , -- Where each frame is (Mp4.sampleAt)
      table : LargeData Bytes
    }


{-| The AAC sound of an MP4 file in fragments that is played while it is downloaded (Streamed.elm). The AudioFile's bytes are the
file's start, up to the end of its index.
-}
type alias AacPieces =
    { info : Aac.Info
    , -- As `AacTrack`'s
      skip : Int
    , samples : Int
    , pieces : Mp4.Pieces
    , -- Those that are there, by their number
      have : Dict Int AacPiece
    }


{-| `first` is the number of its first frame in the whole sound.
-}
type alias AacPiece =
    { first : Int, bytes : LargeData Bytes, frames : Array Mp4.Sample }


{-| Whether some bytes start as a sound file does: with an ID3 tag (the song's name and so on)
or an MP3 frame, or as an XM file, an Ogg one, or an MP4 one, which can have only a video too. Text and pictures don't. `fromBytes` is the
real check.
-}
isSoundFile : LargeData Bytes -> Bool
isSoundFile bytes =
    case
        Bytes.Decode.decode
            (Bytes.Decode.map3
                (\a b c -> [ a, b, c ])
                Bytes.Decode.unsignedInt8
                Bytes.Decode.unsignedInt8
                Bytes.Decode.unsignedInt8
            )
            (LargeData.slice 0 3 bytes)
    of
        Just [ 0x49, 0x44, 0x33 ] ->
            True

        Just (0xFF :: second :: _) ->
            -- The frame's 11 bits of 1, a version there is, and layer 3.
            second >= 0xE0 && modBy 32 second // 8 /= 1 && modBy 8 second // 2 == 1

        _ ->
            Mp4.isMp4 bytes
                || Ogg.isOgg (read bytes)
                || Xm.isXm bytes
                || ElmDoom.Audio.Music.isSong (LargeData.slice 0 12 bytes)


{-| What the names of the files that `fromBytes` reads end with, in small letters.
-}
fileEndings : List String
fileEndings =
    [ ".mp3", ".m4a", ".ogg", ".oga", ".xm" ]


{-| A sound file's name without its ending; any other name as it is.
-}
withoutEnding : String -> String
withoutEnding name =
    case List.filter (\ending -> String.endsWith ending (String.toLower name)) fileEndings of
        ending :: _ ->
            String.dropRight (String.length ending) name

        [] ->
            name


{-| Checks a sound file: an MP3, an MP4 (`.m4a`, `.mp4`) with AAC sound, an Ogg file with Vorbis sound, an XM (FastTracker 2's
songs), or a song of Doom's (ElmDoom.Audio.Music). This goes through all of it, without decoding it,
which takes some milliseconds for a song. The error says what is wrong with it, as in "it isn't an MP3
file".
-}
fromBytes : LargeData Bytes -> Result String AudioFile
fromBytes bytes =
    if Mp4.isMp4 bytes then
        Mp4.tracks bytes
            |> Result.andThen (\tracks -> tracks.audio |> Maybe.withDefault (Err "it has no sound"))
            |> Result.andThen (fromTrack bytes)

    else if Ogg.isOgg (read bytes) then
        Vorbis.info (read bytes)
            |> Result.map
                (\info ->
                    AudioFile { id = Audio.SourceId.fromInt (contentId bytes), bytes = bytes, format = OggFormat info }
                )

    else if Xm.isXm bytes then
        Xm.info bytes
            |> Result.map
                (\info ->
                    AudioFile { id = Audio.SourceId.fromInt (contentId bytes), bytes = bytes, format = XmFormat info }
                )

    else if ElmDoom.Audio.Music.isSong (LargeData.slice 0 12 bytes) then
        ElmDoom.Audio.Music.info (LargeData.get bytes)
            |> Result.map
                (\info ->
                    AudioFile { id = Audio.SourceId.fromInt (contentId bytes), bytes = bytes, format = DoomFormat info }
                )

    else
        Mp3.info (read bytes)
            |> Result.map
                (\info ->
                    AudioFile { id = Audio.SourceId.fromInt (contentId bytes), bytes = bytes, format = Mp3Format info }
                )


{-| The sound of an MP4 file, which `Mp4.tracks` found in it.
-}
fromTrack : LargeData Bytes -> Mp4.AudioTrack -> Result String AudioFile
fromTrack bytes track =
    Aac.info track.config
        |> Result.andThen
            (\info ->
                let
                    all : Int
                    all =
                        track.sampleCount * Aac.samplesPerFrame

                    toSamples : Duration -> Int
                    toSamples time =
                        round (Duration.inSeconds time * toFloat info.sampleRate)

                    skip : Int
                    skip =
                        clamp 0 all (toSamples track.start)
                in
                if all == 0 then
                    Err "its sound is empty"

                else
                    Ok
                        (AudioFile
                            { id = Audio.SourceId.fromInt (contentId bytes)
                            , bytes = bytes
                            , format =
                                AacFormat
                                    { info = info
                                    , skip = skip
                                    , samples = clamp 0 (all - skip) (toSamples track.duration)
                                    , frames = track.sampleCount
                                    , table = track.table
                                    }
                            }
                        )
            )


{-| From the start of an MP4 file in fragments, up to the end of its index. None of the pieces are there yet, and what isn't
there is silent.
-}
inPieces : LargeData Bytes -> Result String AudioFile
inPieces start =
    Mp4.audioInPieces start
        |> Result.andThen (\( track, all ) -> Aac.info track.config |> Result.map (\info -> ( track, all, info )))
        |> Result.map
            (\( track, all, info ) ->
                AudioFile
                    { id = Audio.SourceId.fromInt (contentId start)
                    , bytes = start
                    , format =
                        AacPiecesFormat
                            { info = info
                            , skip = round (Duration.inSeconds track.start * toFloat info.sampleRate) |> max 0
                            , samples = round (Duration.inSeconds (Mp4.lengthOf all) * toFloat info.sampleRate)
                            , pieces = all
                            , have = Dict.empty
                            }
                    }
            )


{-| Where the pieces of a sound in pieces are, by their number.
-}
pieces : AudioFile -> Array Mp4.Piece
pieces (AudioFile file) =
    case file.format of
        AacPiecesFormat track ->
            track.pieces.all

        Mp3Format _ ->
            Array.empty

        AacFormat _ ->
            Array.empty

        OggFormat _ ->
            Array.empty

        XmFormat _ ->
            Array.empty

        DoomFormat _ ->
            Array.empty


{-| Changes which pieces are there. That makes it another file for the audio process, with another id, which
goes on where the one before it was.
-}
changePieces : (AacPieces -> Dict Int AacPiece) -> AudioFile -> AudioFile
changePieces change (AudioFile file) =
    case file.format of
        AacPiecesFormat track ->
            let
                have : Dict Int AacPiece
                have =
                    change track
            in
            AudioFile
                { file
                    | format = AacPiecesFormat { track | have = have }
                    , id =
                        Audio.SourceId.fromInt
                            (Dict.foldl
                                (\number _ hash -> modBy 4294967296 (33 * hash + number + 1))
                                (contentId file.bytes)
                                have
                            )
                }

        Mp3Format _ ->
            AudioFile file

        AacFormat _ ->
            AudioFile file

        OggFormat _ ->
            AudioFile file

        XmFormat _ ->
            AudioFile file

        DoomFormat _ ->
            AudioFile file


withPiece : Int -> LargeData Bytes -> AudioFile -> AudioFile
withPiece number bytes file =
    changePieces
        (\track ->
            let
                frames : Array Mp4.Picture
                frames =
                    Mp4.picturesIn track.pieces (LargeData.get bytes)

                start : Float
                start =
                    Array.get 0 frames |> Maybe.map (\frame -> Duration.inSeconds frame.time) |> Maybe.withDefault 0
            in
            Dict.insert number
                { first = round (start * toFloat track.info.sampleRate / toFloat Aac.samplesPerFrame)
                , bytes = bytes
                , frames = Array.map (\frame -> { offset = frame.offset, size = frame.size }) frames
                }
                track.have
        )
        file


{-| Without the pieces this says True for.
-}
withoutPieces : (Int -> Bool) -> AudioFile -> AudioFile
withoutPieces isGone file =
    if List.any isGone (havePieces file) then
        changePieces (\track -> Dict.filter (\number _ -> not (isGone number)) track.have) file

    else
        file


hasPiece : Int -> AudioFile -> Bool
hasPiece number file =
    List.member number (havePieces file)


{-| Up to when all of the sound from this moment on is there.
-}
readyUntil : Duration -> AudioFile -> Duration
readyUntil time (AudioFile file) =
    case file.format of
        AacPiecesFormat track ->
            Mp4.readyUntil time track.pieces (\number -> Dict.member number track.have)

        Mp3Format _ ->
            duration (AudioFile file)

        AacFormat _ ->
            duration (AudioFile file)

        OggFormat _ ->
            duration (AudioFile file)

        XmFormat _ ->
            duration (AudioFile file)

        DoomFormat _ ->
            duration (AudioFile file)


havePieces : AudioFile -> List Int
havePieces (AudioFile file) =
    case file.format of
        AacPiecesFormat track ->
            Dict.keys track.have

        Mp3Format _ ->
            []

        AacFormat _ ->
            []

        OggFormat _ ->
            []

        XmFormat _ ->
            []

        DoomFormat _ ->
            []


read : LargeData Bytes -> Int -> Int -> Bytes
read bytes from to =
    LargeData.slice from to bytes


{-| How long it plays for.
-}
duration : AudioFile -> Duration
duration file =
    Duration.seconds (toFloat (sampleCount file) / toFloat (max 1 (sampleRate file)))


{-| What a song is called and who made it, as its file says. Empty when it doesn't.
-}
type alias Tags =
    { title : String, artist : String }


{-| Reads the file's start for them, so do it once, when the file is added to something.
-}
tags : AudioFile -> Tags
tags (AudioFile file) =
    case file.format of
        Mp3Format _ ->
            { title = "", artist = "" }

        AacFormat _ ->
            { title = "", artist = "" }

        AacPiecesFormat _ ->
            { title = "", artist = "" }

        OggFormat info ->
            Vorbis.tags (read file.bytes) info

        XmFormat _ ->
            -- Nothing in the file is meant for who made it.
            { title = Xm.title file.bytes, artist = "" }

        DoomFormat _ ->
            { title = "", artist = "" }


{-| A number worked out from the file's length and 64 parts of it, evenly spread, by which the
audio process knows it (Audio.elm's `Voice`).
-}
contentId : LargeData Bytes -> Int
contentId bytes =
    let
        width : Int
        width =
            LargeData.width bytes

        parts : Bytes
        parts =
            List.range 0 63
                |> List.map (\i -> LargeData.slice (i * width // 64) (i * width // 64 + 32) bytes |> Bytes.Encode.bytes)
                |> Bytes.Encode.sequence
                |> Bytes.Encode.encode
    in
    -- As Audio.elm's sourceId.
    FlatArray.foldl
        (\word hash -> modBy 4294967296 (33 * hash + word))
        (modBy 4294967296 (5381 + width))
        (ByteWords.fromBytes parts)


id : AudioFile -> Audio.SourceId.SourceId
id (AudioFile file) =
    file.id


{-| The file itself, and what kind of file it is (its MIME type): to send it somewhere. Of one in pieces it is only the start.
-}
contents : AudioFile -> { bytes : LargeData Bytes, mimeType : String }
contents (AudioFile data) =
    { bytes = data.bytes
    , mimeType =
        case data.format of
            Mp3Format _ ->
                "audio/mpeg"

            AacFormat _ ->
                "audio/mp4"

            AacPiecesFormat _ ->
                "audio/mp4"

            OggFormat _ ->
                "audio/ogg"

            XmFormat _ ->
                "audio/xm"

            DoomFormat _ ->
                -- A kind of our own.
                "application/octet-stream"
    }


sampleRate : AudioFile -> Int
sampleRate (AudioFile file) =
    case file.format of
        Mp3Format info ->
            info.sampleRate

        AacFormat track ->
            track.info.sampleRate

        AacPiecesFormat track ->
            track.info.sampleRate

        OggFormat info ->
            info.sampleRate

        XmFormat _ ->
            Xm.sampleRate

        DoomFormat _ ->
            ElmDoom.Audio.Music.sampleRate


channels : AudioFile -> Int
channels (AudioFile file) =
    case file.format of
        Mp3Format info ->
            info.channels

        AacFormat track ->
            track.info.channels

        AacPiecesFormat track ->
            track.info.channels

        OggFormat info ->
            info.channels

        XmFormat _ ->
            2

        DoomFormat _ ->
            1


{-| How many samples each channel has.
-}
sampleCount : AudioFile -> Int
sampleCount (AudioFile file) =
    case file.format of
        Mp3Format info ->
            info.samples

        AacFormat track ->
            track.samples

        AacPiecesFormat track ->
            track.samples

        OggFormat info ->
            info.samples

        XmFormat info ->
            info.samples

        DoomFormat info ->
            info.samples



-- ON ITS WAY TO THE AUDIO PROCESS


{-| The file for the audio process. With a data disk (`onDisk`) that is the name of the file
that has the bytes (Wire.storeBytes writes it now, if no snapshot has yet), so the audio
process reads what it plays from there; without one, the bytes.
-}
encode : { onDisk : Bool } -> AudioFile -> Bytes.Encode.Encoder
encode { onDisk } (AudioFile file) =
    Bytes.Encode.sequence
        [ Postcard.unsigned (Audio.SourceId.toInt file.id)
        , encodeLarge onDisk file.bytes
        , case file.format of
            Mp3Format info ->
                Postcard.variant 0
                    [ Postcard.unsigned info.sampleRate
                    , Postcard.unsigned info.channels
                    , Postcard.unsigned info.frames
                    , Postcard.unsigned info.skip
                    , Postcard.unsigned info.samples
                    , Postcard.list Postcard.unsigned info.seekPoints
                    ]

            AacFormat track ->
                Postcard.variant 1
                    [ Postcard.unsigned track.info.sampleRate
                    , Postcard.unsigned track.info.channels
                    , Postcard.unsigned track.info.rate
                    , Postcard.unsigned track.skip
                    , Postcard.unsigned track.samples
                    , Postcard.unsigned track.frames
                    , encodeLarge onDisk track.table
                    ]

            OggFormat info ->
                Postcard.variant 2
                    [ Postcard.unsigned info.sampleRate
                    , Postcard.unsigned info.channels
                    , Postcard.unsigned info.stream
                    , Postcard.unsigned info.skip
                    , Postcard.unsigned info.samples
                    , Postcard.list
                        (\point ->
                            Bytes.Encode.sequence [ Postcard.unsigned point.page, Postcard.unsigned point.samples ]
                        )
                        info.points
                    ]

            XmFormat info ->
                Postcard.variant 3 [ Postcard.unsigned info.samples ]

            DoomFormat info ->
                Postcard.variant 5 [ Postcard.unsigned info.samples ]

            AacPiecesFormat track ->
                -- Where the pieces are in the file is only for downloading them.
                Postcard.variant 4
                    [ Postcard.unsigned track.info.sampleRate
                    , Postcard.unsigned track.info.channels
                    , Postcard.unsigned track.info.rate
                    , Postcard.unsigned track.skip
                    , Postcard.unsigned track.samples
                    , Postcard.list
                        (\( number, piece ) ->
                            Bytes.Encode.sequence
                                [ Postcard.unsigned number
                                , Postcard.unsigned piece.first
                                , encodeLarge onDisk piece.bytes
                                , Postcard.list
                                    (\frame ->
                                        Bytes.Encode.sequence
                                            [ Postcard.unsigned frame.offset, Postcard.unsigned frame.size ]
                                    )
                                    (Array.toList piece.frames)
                                ]
                        )
                        (Dict.toList track.have)
                    ]
        ]


encodeLarge : Bool -> LargeData Bytes -> Bytes.Encode.Encoder
encodeLarge onDisk large =
    if onDisk then
        Postcard.variant 1 [ Postcard.string (Wire.storeBytes large) ]

    else
        Postcard.variant 0 [ Postcard.bytes (LargeData.get large) ]


decodeLarge : Bytes.Decode.Decoder (Maybe (LargeData Bytes))
decodeLarge =
    Postcard.decodeUnsigned
        |> Bytes.Decode.andThen
            (\tag ->
                if tag == 1 then
                    Bytes.Decode.map Wire.storedBytes Postcard.decodeString

                else
                    Bytes.Decode.map (\bytes -> Just (LargeData.set bytes)) Postcard.decodeBytes
            )


{-| What `encode` wrote; Nothing when the file isn't on the disk.
-}
decode : Bytes.Decode.Decoder (Maybe AudioFile)
decode =
    Bytes.Decode.map3
        (\fileId bytes format ->
            Maybe.map2
                (\foundBytes foundFormat ->
                    AudioFile { id = Audio.SourceId.fromInt fileId, bytes = foundBytes, format = foundFormat }
                )
                bytes
                format
        )
        Postcard.decodeUnsigned
        decodeLarge
        (Postcard.decodeUnsigned
            |> Bytes.Decode.andThen
                (\tag ->
                    if tag == 0 then
                        Bytes.Decode.map5
                            (\rate channelCount frames skip ( samples, seekPoints ) ->
                                Just (Mp3Format (Mp3.Info rate channelCount frames skip samples seekPoints))
                            )
                            Postcard.decodeUnsigned
                            Postcard.decodeUnsigned
                            Postcard.decodeUnsigned
                            Postcard.decodeUnsigned
                            (Postcard.decodeTuple Postcard.decodeUnsigned (Postcard.decodeList Postcard.decodeUnsigned))

                    else if tag == 2 then
                        Bytes.Decode.map5
                            (\rate channelCount stream skip ( samples, points ) ->
                                Just (OggFormat (Vorbis.Info rate channelCount stream skip samples points))
                            )
                            Postcard.decodeUnsigned
                            Postcard.decodeUnsigned
                            Postcard.decodeUnsigned
                            Postcard.decodeUnsigned
                            (Postcard.decodeTuple
                                Postcard.decodeUnsigned
                                (Postcard.decodeList
                                    (Bytes.Decode.map2 Vorbis.Point Postcard.decodeUnsigned Postcard.decodeUnsigned)
                                )
                            )

                    else if tag == 3 then
                        Bytes.Decode.map (\samples -> Just (XmFormat { samples = samples })) Postcard.decodeUnsigned

                    else if tag == 5 then
                        Bytes.Decode.map (\samples -> Just (DoomFormat { samples = samples })) Postcard.decodeUnsigned

                    else if tag == 4 then
                        Bytes.Decode.map4
                            (\info skip samples have ->
                                -- A piece that isn't on the disk is silent.
                                Just
                                    (AacPiecesFormat
                                        { info = info
                                        , skip = skip
                                        , samples = samples
                                        , pieces = { ticks = 1, start = 0, all = Array.empty }
                                        , have = List.filterMap identity have |> Dict.fromList
                                        }
                                    )
                            )
                            (Bytes.Decode.map3
                                Aac.Info
                                Postcard.decodeUnsigned
                                Postcard.decodeUnsigned
                                Postcard.decodeUnsigned
                            )
                            Postcard.decodeUnsigned
                            Postcard.decodeUnsigned
                            (Postcard.decodeList
                                (Bytes.Decode.map4
                                    (\number first bytes frames ->
                                        Maybe.map
                                            (\found ->
                                                ( number
                                                , { first = first, bytes = found, frames = Array.fromList frames }
                                                )
                                            )
                                            bytes
                                    )
                                    Postcard.decodeUnsigned
                                    Postcard.decodeUnsigned
                                    decodeLarge
                                    (Postcard.decodeList
                                        (Bytes.Decode.map2 Mp4.Sample Postcard.decodeUnsigned Postcard.decodeUnsigned)
                                    )
                                )
                            )

                    else
                        Bytes.Decode.map5
                            (\info skip samples frames table ->
                                Maybe.map
                                    (\found ->
                                        AacFormat
                                            { info = info
                                            , skip = skip
                                            , samples = samples
                                            , frames = frames
                                            , table = found
                                            }
                                    )
                                    table
                            )
                            (Bytes.Decode.map3
                                Aac.Info
                                Postcard.decodeUnsigned
                                Postcard.decodeUnsigned
                                Postcard.decodeUnsigned
                            )
                            Postcard.decodeUnsigned
                            Postcard.decodeUnsigned
                            Postcard.decodeUnsigned
                            decodeLarge
                )
        )



-- DECODING


type Decoder
    = Mp3Decoder Mp3.Decoder
      -- The frame it decodes next, and what the one before left for it.
    | AacDecoder Int Aac.State
    | OggDecoder Vorbis.Decoder
    | XmDecoder Xm.Decoder
    | DoomDecoder ElmDoom.Audio.Music.Decoder


{-| The block a sample is in, and where in it.
-}
blockAt : Int -> AudioFile -> { block : Int, index : Int }
blockAt sample (AudioFile file) =
    case file.format of
        Mp3Format info ->
            let
                size : Int
                size =
                    Mp3.samplesPerFrame info.sampleRate
            in
            { block = (sample + info.skip) // size, index = modBy size (sample + info.skip) }

        AacFormat track ->
            { block = (sample + track.skip) // Aac.samplesPerFrame
            , index = modBy Aac.samplesPerFrame (sample + track.skip)
            }

        AacPiecesFormat track ->
            { block = (sample + track.skip) // Aac.samplesPerFrame
            , index = modBy Aac.samplesPerFrame (sample + track.skip)
            }

        OggFormat info ->
            let
                size : Int
                size =
                    Vorbis.samplesPerBlock info.sampleRate
            in
            { block = (sample + info.skip) // size, index = modBy size (sample + info.skip) }

        XmFormat _ ->
            { block = sample // Xm.samplesPerBlock, index = modBy Xm.samplesPerBlock sample }

        DoomFormat _ ->
            { block = sample // ElmDoom.Audio.Music.samplesPerBlock
            , index = modBy ElmDoom.Audio.Music.samplesPerBlock sample
            }


{-| A decoder whose next block is this one.
-}
decoderAt : Int -> AudioFile -> Decoder
decoderAt block (AudioFile file) =
    case file.format of
        Mp3Format info ->
            Mp3Decoder (Mp3.startAt (read file.bytes) info block)

        AacFormat track ->
            aacDecoderAt block track.info (aacFrame file.bytes track)

        AacPiecesFormat track ->
            aacDecoderAt block track.info (pieceFrame track)

        OggFormat info ->
            OggDecoder (Vorbis.startAt (read file.bytes) info block)

        XmFormat _ ->
            XmDecoder (Xm.startAt file.bytes block)

        DoomFormat _ ->
            DoomDecoder (ElmDoom.Audio.Music.startAt (LargeData.get file.bytes) block)


{-| A frame has the end of the one before it in it.
-}
aacDecoderAt : Int -> Aac.Info -> (Int -> Bytes) -> Decoder
aacDecoderAt block info frame =
    if block == 0 then
        AacDecoder 0 Aac.silent

    else
        AacDecoder block (Aac.decodeFrame info (block - 1) (frame (block - 1)) Aac.silent |> Tuple.second)


{-| A frame of a sound in pieces: no bytes, which is silent, when its piece isn't there.
-}
pieceFrame : AacPieces -> Int -> Bytes
pieceFrame track index =
    Dict.values track.have
        |> List.filter (\piece -> piece.first <= index && index < piece.first + Array.length piece.frames)
        |> List.head
        |> Maybe.andThen
            (\piece ->
                Array.get (index - piece.first) piece.frames
                    |> Maybe.map (\{ offset, size } -> LargeData.slice offset (offset + size) piece.bytes)
            )
        |> Maybe.withDefault (Bytes.Encode.encode (Bytes.Encode.sequence []))


aacFrame : LargeData Bytes -> AacTrack -> Int -> Bytes
aacFrame bytes track index =
    case Mp4.sampleAt index track.table of
        Just { offset, size } ->
            LargeData.slice offset (offset + size) bytes

        Nothing ->
            LargeData.slice 0 0 bytes


{-| The next block's samples (from -1 to 1, the channels interleaved), and the decoder after
it; Nothing at the end of the file.
-}
nextBlock : AudioFile -> Decoder -> Maybe ( FlatArray Float, Decoder )
nextBlock (AudioFile file) decoder =
    case file.format of
        Mp3Format _ ->
            case decoder of
                Mp3Decoder mp3 ->
                    Mp3.next (read file.bytes) mp3 |> Maybe.map (Tuple.mapSecond Mp3Decoder)

                AacDecoder _ _ ->
                    Nothing

                OggDecoder _ ->
                    Nothing

                XmDecoder _ ->
                    Nothing

                DoomDecoder _ ->
                    Nothing

        AacFormat track ->
            case decoder of
                AacDecoder index state ->
                    if index >= track.frames then
                        Nothing

                    else
                        Aac.decodeFrame track.info index (aacFrame file.bytes track index) state
                            |> Tuple.mapSecond (AacDecoder (index + 1))
                            |> Just

                Mp3Decoder _ ->
                    Nothing

                OggDecoder _ ->
                    Nothing

                XmDecoder _ ->
                    Nothing

                DoomDecoder _ ->
                    Nothing

        AacPiecesFormat track ->
            case decoder of
                AacDecoder index state ->
                    if index * Aac.samplesPerFrame >= track.skip + track.samples then
                        Nothing

                    else
                        Aac.decodeFrame track.info index (pieceFrame track index) state
                            |> Tuple.mapSecond (AacDecoder (index + 1))
                            |> Just

                Mp3Decoder _ ->
                    Nothing

                OggDecoder _ ->
                    Nothing

                XmDecoder _ ->
                    Nothing

                DoomDecoder _ ->
                    Nothing

        OggFormat info ->
            case decoder of
                OggDecoder ogg ->
                    Vorbis.next (read file.bytes) info ogg |> Maybe.map (Tuple.mapSecond OggDecoder)

                Mp3Decoder _ ->
                    Nothing

                AacDecoder _ _ ->
                    Nothing

                XmDecoder _ ->
                    Nothing

                DoomDecoder _ ->
                    Nothing

        XmFormat _ ->
            case decoder of
                XmDecoder xm ->
                    Xm.next xm |> Maybe.map (Tuple.mapSecond XmDecoder)

                OggDecoder _ ->
                    Nothing

                Mp3Decoder _ ->
                    Nothing

                AacDecoder _ _ ->
                    Nothing

                DoomDecoder _ ->
                    Nothing

        DoomFormat _ ->
            case decoder of
                DoomDecoder song ->
                    ElmDoom.Audio.Music.next song |> Maybe.map (Tuple.mapSecond DoomDecoder)

                XmDecoder _ ->
                    Nothing

                OggDecoder _ ->
                    Nothing

                Mp3Decoder _ ->
                    Nothing

                AacDecoder _ _ ->
                    Nothing
