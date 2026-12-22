module AudioFile exposing
    ( AudioFile, isSoundFile, fromBytes, duration
    , id, sampleRate, channels, sampleCount, encode, decode
    , Decoder, blockAt, decoderAt, nextBlock
    )

{-| A sound file, such as an MP3, that is decoded as it plays (Audio.fromFile) rather than
all at once: a song's samples take ten times the memory of its file.

`fromBytes` checks the file, once, and finds out how long it is and where to start reading
to play it from any moment. Keep the AudioFile in the Model: its bytes are LargeData, so
they stay on the disk.

@docs AudioFile, isSoundFile, fromBytes, duration


# For Audio.elm and the audio process

@docs id, sampleRate, channels, sampleCount, encode, decode


# Decoding

A file is decoded in blocks (an MP3's frames), each a number of samples of every channel.

@docs Decoder, blockAt, decoderAt, nextBlock

-}

import ByteWords
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Duration exposing (Duration)
import FlatArray exposing (FlatArray)
import LargeData exposing (LargeData)
import Mp3
import Postcard
import Wire


{-| A sound file that has been checked.
-}
type AudioFile
    = AudioFile
        { id : Int
        , bytes : LargeData Bytes
        , format : Format
        }


type Format
    = Mp3Format Mp3.Info


{-| Whether some bytes start as a sound file does: with an ID3 tag (the song's name and so on)
or an MP3 frame. Text and pictures don't. `fromBytes` is the real check.
-}
isSoundFile : LargeData Bytes -> Bool
isSoundFile bytes =
    case Bytes.Decode.decode (Bytes.Decode.map3 (\a b c -> [ a, b, c ]) Bytes.Decode.unsignedInt8 Bytes.Decode.unsignedInt8 Bytes.Decode.unsignedInt8) (LargeData.slice 0 3 bytes) of
        Just [ 0x49, 0x44, 0x33 ] ->
            True

        Just (0xFF :: second :: _) ->
            -- The frame's 11 bits of 1, a version there is, and layer 3.
            second >= 0xE0 && modBy 32 second // 8 /= 1 && modBy 8 second // 2 == 1

        _ ->
            False


{-| Checks a sound file: an MP3, so far. This goes through all of it, without decoding it,
which takes some milliseconds for a song. The error says what is wrong with it, as in "it isn't an MP3
file".
-}
fromBytes : LargeData Bytes -> Result String AudioFile
fromBytes bytes =
    Mp3.info (read bytes)
        |> Result.map (\info -> AudioFile { id = contentId bytes, bytes = bytes, format = Mp3Format info })


read : LargeData Bytes -> Mp3.Read
read bytes from to =
    LargeData.slice from to bytes


{-| How long it plays for.
-}
duration : AudioFile -> Duration
duration file =
    Duration.seconds (toFloat (sampleCount file) / toFloat (max 1 (sampleRate file)))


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
    FlatArray.foldl (\word hash -> modBy 4294967296 (33 * hash + word)) (modBy 4294967296 (5381 + width)) (ByteWords.fromBytes parts)


id : AudioFile -> Int
id (AudioFile file) =
    file.id


sampleRate : AudioFile -> Int
sampleRate (AudioFile file) =
    case file.format of
        Mp3Format info ->
            info.sampleRate


channels : AudioFile -> Int
channels (AudioFile file) =
    case file.format of
        Mp3Format info ->
            info.channels


{-| How many samples each channel has.
-}
sampleCount : AudioFile -> Int
sampleCount (AudioFile file) =
    case file.format of
        Mp3Format info ->
            info.samples



-- ON ITS WAY TO THE AUDIO PROCESS


{-| The file for the audio process. With a data disk (`onDisk`) that is the name of the file
that has the bytes (LargeData.store writes it now, if no snapshot has yet), so the audio
process reads what it plays from there; without one, the bytes.
-}
encode : { onDisk : Bool } -> AudioFile -> Bytes.Encode.Encoder
encode { onDisk } (AudioFile file) =
    Bytes.Encode.sequence
        [ Postcard.unsigned file.id
        , if onDisk then
            -- Format 0 is a file that every version reads the same way, as the host's.
            Postcard.variant 1 [ Postcard.string (LargeData.store bytesType 0 (\bytes -> Bytes.Encode.encode (Wire.encodeBytes bytes)) Wire.decodeBytes file.bytes) ]

          else
            Postcard.variant 0 [ Postcard.bytes (LargeData.get file.bytes) ]
        , case file.format of
            Mp3Format info ->
                Bytes.Encode.sequence
                    [ Postcard.unsigned info.sampleRate
                    , Postcard.unsigned info.channels
                    , Postcard.unsigned info.frames
                    , Postcard.unsigned info.skip
                    , Postcard.unsigned info.samples
                    , Postcard.list Postcard.unsigned info.seekPoints
                    ]
        ]


{-| What `encode` wrote; Nothing when the file isn't on the disk.
-}
decode : Bytes.Decode.Decoder (Maybe AudioFile)
decode =
    Bytes.Decode.map3
        (\fileId bytes info -> Maybe.map (\found -> AudioFile { id = fileId, bytes = found, format = Mp3Format info }) bytes)
        Postcard.decodeUnsigned
        (Postcard.decodeUnsigned
            |> Bytes.Decode.andThen
                (\tag ->
                    if tag == 1 then
                        Bytes.Decode.map (LargeData.stored { typeName = bytesType, current = True } (Bytes.Decode.decode Wire.decodeBytes)) Postcard.decodeString

                    else
                        Bytes.Decode.map (\bytes -> Just (LargeData.set bytes)) Postcard.decodeBytes
                )
        )
        (Bytes.Decode.map5 (\rate channelCount frames skip ( samples, seekPoints ) -> Mp3.Info rate channelCount frames skip samples seekPoints)
            Postcard.decodeUnsigned
            Postcard.decodeUnsigned
            Postcard.decodeUnsigned
            Postcard.decodeUnsigned
            (Postcard.decodeTuple Postcard.decodeUnsigned (Postcard.decodeList Postcard.decodeUnsigned))
        )


{-| The name tools/wire has for Bytes (as in HostMessage.elm).
-}
bytesType : String
bytesType =
    "Bytes.Bytes"



-- DECODING


type Decoder
    = Mp3Decoder Mp3.Decoder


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


{-| A decoder whose next block is this one.
-}
decoderAt : Int -> AudioFile -> Decoder
decoderAt block (AudioFile file) =
    case file.format of
        Mp3Format info ->
            Mp3Decoder (Mp3.startAt (read file.bytes) info block)


{-| The next block's samples (from -1 to 1, the channels interleaved), and the decoder after
it; Nothing at the end of the file.
-}
nextBlock : AudioFile -> Decoder -> Maybe ( FlatArray Float, Decoder )
nextBlock (AudioFile file) (Mp3Decoder decoder) =
    Mp3.next (read file.bytes) decoder |> Maybe.map (Tuple.mapSecond Mp3Decoder)
