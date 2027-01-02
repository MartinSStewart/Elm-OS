module AudioStream exposing (Stream, open, file, prepare, isReady, keepOnly, sampleAt)

{-| A sound file being played by the audio process (AudioMix.elm): the blocks of it that are
decoded, and decoders to go on from where they stopped.

All of this is only kept to save work. Any block can be decoded at any time, with the same
samples, so nothing here changes what is heard.

@docs Stream, open, file, prepare, isReady, keepOnly, sampleAt

-}

import AudioFile exposing (AudioFile)
import Dict exposing (Dict)
import FlatArray exposing (FlatArray)
import Set exposing (Set)


type Stream
    = Stream
        { file : AudioFile
        , blocks : Dict Int (FlatArray Float)
        , -- By the block each would decode next
          decoders : Dict Int AudioFile.Decoder
        }


open : AudioFile -> Stream
open audioFile =
    Stream { file = audioFile, blocks = Dict.empty, decoders = Dict.empty }


file : Stream -> AudioFile
file (Stream stream) =
    stream.file


isReady : Int -> Stream -> Bool
isReady block (Stream stream) =
    Dict.member block stream.blocks


{-| Decodes this block, if it isn't yet: with the decoder that has just done the one before,
or else a new one.
-}
prepare : Int -> Stream -> Stream
prepare block (Stream stream) =
    if Dict.member block stream.blocks then
        Stream stream

    else
        let
            decoder : AudioFile.Decoder
            decoder =
                case Dict.get block stream.decoders of
                    Just ready ->
                        ready

                    Nothing ->
                        AudioFile.decoderAt block stream.file
        in
        case AudioFile.nextBlock stream.file decoder of
            Just ( samples, after ) ->
                Stream
                    { stream
                        | blocks = Dict.insert block samples stream.blocks
                        , decoders = stream.decoders |> Dict.remove block |> Dict.insert (block + 1) after
                    }

            Nothing ->
                -- Past the end, or the file is cut short: silence.
                Stream { stream | blocks = Dict.insert block FlatArray.empty stream.blocks }


{-| Forgets the other blocks, and the decoders that aren't at one of these or just after.
-}
keepOnly : Set Int -> Stream -> Stream
keepOnly blocks (Stream stream) =
    Stream
        { stream
            | blocks = Dict.filter (\block _ -> Set.member block blocks) stream.blocks
            , decoders =
                Dict.filter
                    (\block _ -> Set.member block blocks || Set.member (block - 1) blocks)
                    stream.decoders
        }


{-| A sample of a channel, from -1 to 1; 0 if its block isn't ready.
-}
sampleAt : Int -> Int -> Stream -> Float
sampleAt channel sample (Stream stream) =
    let
        place : { block : Int, index : Int }
        place =
            AudioFile.blockAt sample stream.file
    in
    Dict.get place.block stream.blocks
        |> Maybe.andThen (FlatArray.get (place.index * AudioFile.channels stream.file + channel))
        |> Maybe.withDefault 0
