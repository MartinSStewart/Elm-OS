module Mp3 exposing
    ( Read, Info, info, samplesPerFrame
    , Decoder, startAt, next
    )

{-| Decodes MP3 (MPEG-1, 2 and 2.5 audio, layer 3: ISO 11172-3 and 13818-3), a frame at
a time, so that a song can be decoded as it is played.

The file is read through a function that gives a part of it (`Read`), so it never has to
be in memory whole: `info` goes through its frame headers once, and a `Decoder` reads each
frame when it gets to it.

What a frame sounds like also depends on the frames just before it: some of its bits may be
in them (the "bit reservoir"), and its start overlaps their end. `startAt` therefore
starts a little earlier and throws that away, so a frame decodes to the same samples
wherever decoding started.

Not read: layers 1 and 2, and "free format" files, whose headers don't say their bitrate.

@docs Read, Info, info, samplesPerFrame
@docs Decoder, startAt, next

-}

import Array exposing (Array)
import Bitwise
import ByteWords
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import FlatArray exposing (FlatArray)


{-| The bytes of the file from one place up to another (cut to the file).
-}
type alias Read =
    Int -> Int -> Bytes


{-| What `info` finds out about a file, all that is needed to play it from anywhere.
-}
type alias Info =
    { sampleRate : Int
    , channels : Int
    , -- How many frames there are, each `samplesPerFrame` samples (of each channel).
      frames : Int
    , -- The samples to leave out at the start, which the encoder and decoder add, and how
      -- many there are after them, without those the encoder filled the last frame up with.
      -- Only files that say how many there are (LAME's tag) have any to leave out.
      skip : Int
    , samples : Int
    , -- Where every `seekGap`th frame starts in the file, from the first.
      seekPoints : List Int
    }


seekGap : Int
seekGap =
    32



-- FRAME HEADERS


type alias Header =
    { -- 1, or 2 for MPEG-2 and 2.5, whose frames are half as long
      version : Int
    , -- Which of the tables of bands (`longBands`, `shortBands`) it uses
      rate : Int
    , sampleRate : Int
    , channels : Int
    , checksum : Bool
    , midSide : Bool
    , intensity : Bool
    , -- In bytes, with the header
      size : Int
    }


{-| Samples of each channel in a frame, at this sample rate.
-}
samplesPerFrame : Int -> Int
samplesPerFrame sampleRate =
    if sampleRate >= 32000 then
        1152

    else
        576


parseHeader : Int -> Maybe Header
parseHeader word =
    let
        field : Int -> Int -> Int
        field shift mask =
            Bitwise.and mask (Bitwise.shiftRightZfBy shift word)

        versionBits : Int
        versionBits =
            field 19 3

        rateBits : Int
        rateBits =
            field 10 3

        kbps : Int
        kbps =
            at (field 12 15)
                (if versionBits == 3 then
                    bitrates

                 else
                    lowBitrates
                )
    in
    if field 21 2047 /= 2047 || versionBits == 1 || field 17 3 /= 1 || rateBits == 3 || kbps == 0 then
        Nothing

    else
        let
            rate : Int
            rate =
                rateBits
                    + (case versionBits of
                        3 ->
                            0

                        2 ->
                            3

                        _ ->
                            6
                      )

            sampleRate : Int
            sampleRate =
                at rate sampleRates

            mode : Int
            mode =
                field 6 3
        in
        Just
            { version =
                if versionBits == 3 then
                    1

                else
                    2
            , rate = rate
            , sampleRate = sampleRate
            , channels =
                if mode == 3 then
                    1

                else
                    2
            , checksum = field 16 1 == 0
            , midSide = mode == 1 && field 5 1 == 1
            , intensity = mode == 1 && field 4 1 == 1
            , size = samplesPerFrame sampleRate // 8 * kbps * 1000 // sampleRate + field 9 1
            }


bitrates : FlatArray Int
bitrates =
    FlatArray.fromList [ 0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 0 ]


lowBitrates : FlatArray Int
lowBitrates =
    FlatArray.fromList [ 0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160, 0 ]


sampleRates : FlatArray Int
sampleRates =
    FlatArray.fromList [ 44100, 48000, 32000, 22050, 24000, 16000, 11025, 12000, 8000 ]


headerAt : Int -> Bytes -> Maybe Header
headerAt pos bytes =
    Bytes.Decode.decode (Bytes.Decode.map2 (\_ word -> word) (Bytes.Decode.bytes pos) (Bytes.Decode.unsignedInt32 Bytes.BE)) bytes
        |> Maybe.andThen parseHeader


{-| A part of the file, read ahead of where it is needed.
-}
type alias Buffer =
    { from : Int, bytes : Bytes }


{-| The buffer, read again from `pos` if it doesn't have the 4 bytes there.
-}
bufferAt : Read -> Int -> Buffer -> Buffer
bufferAt read pos buffer =
    if pos >= buffer.from && pos + 4 <= buffer.from + Bytes.width buffer.bytes then
        buffer

    else
        { from = pos, bytes = read pos (pos + bufferSize) }


bufferSize : Int
bufferSize =
    65536


{-| The first frame at or after `pos`, and where it is, usually right at `pos`. Otherwise
(the start of the file, or something else in the middle of it) the bytes there are
searched for something that looks like a header, with another one where its frame ends.
`like` is the file's first frame, which the others have to be like.
-}
findFrame : Read -> Maybe Header -> Int -> Buffer -> Maybe { at : Int, header : Header, buffer : Buffer }
findFrame read like pos buffer0 =
    let
        buffer : Buffer
        buffer =
            bufferAt read pos buffer0
    in
    case like |> Maybe.andThen (\_ -> headerAt (pos - buffer.from) buffer.bytes) |> Maybe.andThen (sameKind like) of
        Just header ->
            Just { at = pos, header = header, buffer = buffer }

        Nothing ->
            search read like pos (pos + searchSize) buffer


{-| How far to look for the next frame.
-}
searchSize : Int
searchSize =
    1000000


search : Read -> Maybe Header -> Int -> Int -> Buffer -> Maybe { at : Int, header : Header, buffer : Buffer }
search read like pos end buffer0 =
    let
        buffer : Buffer
        buffer =
            bufferAt read pos buffer0
    in
    if pos >= end || pos + 4 > buffer.from + Bytes.width buffer.bytes then
        Nothing

    else
        case headerAt (pos - buffer.from) buffer.bytes |> Maybe.andThen (sameKind like) of
            Just header ->
                let
                    after : Buffer
                    after =
                        bufferAt read (pos + header.size) buffer
                in
                if headerAt (pos + header.size - after.from) after.bytes |> Maybe.andThen (sameKind (Just header)) |> (/=) Nothing then
                    Just { at = pos, header = header, buffer = buffer }

                else
                    search read like (pos + 1) end buffer

            Nothing ->
                search read like (pos + 1) end buffer


sameKind : Maybe Header -> Header -> Maybe Header
sameKind like header =
    case like of
        Just first ->
            if header.rate == first.rate && header.channels == first.channels then
                Just header

            else
                Nothing

        Nothing ->
            Just header



-- THE WHOLE FILE


{-| Goes through the frames of a file of `width` bytes.
-}
info : Read -> Result String Info
info read =
    let
        start : Int
        start =
            afterId3 (read 0 10)
    in
    case findFrame read Nothing start { from = 0, bytes = read 0 bufferSize } of
        Nothing ->
            Err "it isn't an MP3 file"

        Just first ->
            let
                tag : Maybe Tag
                tag =
                    readTag first.header (read first.at (first.at + first.header.size))

                audioStart : Int
                audioStart =
                    if tag == Nothing then
                        first.at

                    else
                        first.at + first.header.size

                found : { frames : Int, seekPoints : List Int }
                found =
                    countFrames read first.header audioStart first.buffer 0 []

                all : Int
                all =
                    found.frames * samplesPerFrame first.header.sampleRate

                ( skip, padding ) =
                    case tag of
                        Just { delay } ->
                            delay |> Maybe.withDefault ( 0, 0 )

                        Nothing ->
                            ( 0, 0 )
            in
            if found.frames == 0 then
                Err "it has no sound"

            else
                Ok
                    { sampleRate = first.header.sampleRate
                    , channels = first.header.channels
                    , frames = found.frames
                    , skip = min all skip
                    , samples = max 0 (min (all - skip) (all - skip - padding))
                    , seekPoints = found.seekPoints
                    }


{-| Where the file goes on after an ID3v2 tag (its title and pictures), if it starts with
one.
-}
afterId3 : Bytes -> Int
afterId3 start =
    Bytes.Decode.decode
        (Bytes.Decode.map3
            (\name _ size ->
                if name == "ID3" then
                    -- Seven bits in each byte.
                    10
                        + Bitwise.and 0x7F size
                        + Bitwise.and 0x3F80 (Bitwise.shiftRightZfBy 1 size)
                        + Bitwise.and 0x001FC000 (Bitwise.shiftRightZfBy 2 size)
                        + Bitwise.and 0x0FE00000 (Bitwise.shiftRightZfBy 3 size)

                else
                    0
            )
            (Bytes.Decode.string 3)
            (Bytes.Decode.bytes 3)
            (Bytes.Decode.unsignedInt32 Bytes.BE)
        )
        start
        |> Maybe.withDefault 0


countFrames : Read -> Header -> Int -> Buffer -> Int -> List Int -> { frames : Int, seekPoints : List Int }
countFrames read like pos buffer count seekPoints =
    case findFrame read (Just like) pos buffer of
        Just found ->
            countFrames read
                like
                (found.at + found.header.size)
                found.buffer
                (count + 1)
                (if modBy seekGap count == 0 then
                    found.at :: seekPoints

                 else
                    seekPoints
                )

        Nothing ->
            { frames = count, seekPoints = List.reverse seekPoints }


{-| The first frame of a file often has no sound but a tag: LAME's (which other encoders
write too) or Fraunhofer's. LAME's has how many samples to leave out at the start and end.
-}
type alias Tag =
    { delay : Maybe ( Int, Int ) }


readTag : Header -> Bytes -> Maybe Tag
readTag header frame =
    let
        tagAt : Int -> Bytes.Decode.Decoder String
        tagAt pos =
            Bytes.Decode.map2 (\_ name -> name) (Bytes.Decode.bytes pos) (Bytes.Decode.string 4)

        after : Int
        after =
            4 + sideInfoSize header

        lame : Bytes.Decode.Decoder (Maybe ( Int, Int ))
        lame =
            tagAt after
                |> Bytes.Decode.andThen (\_ -> Bytes.Decode.unsignedInt32 Bytes.BE)
                |> Bytes.Decode.andThen
                    (\flags ->
                        -- The parts there may be before the encoder's name: how many
                        -- frames, how many bytes, a table of where to seek to, and a quality.
                        Bytes.Decode.bytes
                            (4 * Bitwise.and 1 flags + 2 * Bitwise.and 2 flags + 25 * Bitwise.and 4 flags + Bitwise.shiftRightBy 1 (Bitwise.and 8 flags))
                    )
                |> Bytes.Decode.andThen (\_ -> Bytes.Decode.map2 Tuple.pair Bytes.Decode.unsignedInt8 (Bytes.Decode.bytes 20))
                |> Bytes.Decode.andThen
                    (\( name, _ ) ->
                        Bytes.Decode.map2
                            (\high low ->
                                let
                                    delay : Int
                                    delay =
                                        high * 16 + Bitwise.shiftRightBy 12 low
                                in
                                if name == 0 then
                                    Nothing

                                else
                                    -- The decoder's own delay comes out of the encoder's padding.
                                    Just ( delay + decoderDelay, Bitwise.and 0x0FFF low - decoderDelay )
                            )
                            Bytes.Decode.unsignedInt8
                            (Bytes.Decode.unsignedInt16 Bytes.BE)
                    )
    in
    case Bytes.Decode.decode (tagAt after) frame of
        Just "Xing" ->
            Just { delay = Bytes.Decode.decode lame frame |> Maybe.withDefault Nothing }

        Just "Info" ->
            Just { delay = Bytes.Decode.decode lame frame |> Maybe.withDefault Nothing }

        _ ->
            if Bytes.Decode.decode (tagAt 36) frame == Just "VBRI" then
                Just { delay = Nothing }

            else
                Nothing


{-| How many samples late every MP3 decoder's output is.
-}
decoderDelay : Int
decoderDelay =
    529


sideInfoSize : Header -> Int
sideInfoSize header =
    case ( header.version, header.channels ) of
        ( 1, 1 ) ->
            17

        ( 1, _ ) ->
            32

        ( _, 1 ) ->
            9

        _ ->
            17



-- DECODING


{-| A place in the file, and what the frames before it left for the next one.
-}
type Decoder
    = Decoder
        { info : Info
        , frame : Int
        , pos : Int
        , buffer : Buffer
        , like : Maybe Header
        , -- The last bytes of the frames' main data
          reservoir : Bytes
        , -- Each channel's
          left : Channel
        , right : Channel
        }


type alias Channel =
    { -- The second half of the last block of each band, which the next one is added to
      overlap : FlatArray Float
    , -- The last 15 `cosines` of the bands
      history : FlatArray Float
    }


silentChannel : Channel
silentChannel =
    { overlap = FlatArray.repeat 576 0, history = FlatArray.repeat (15 * 32) 0 }


{-| The frame that `next` decodes, counted from 0.
-}
position : Decoder -> Int
position (Decoder decoder) =
    decoder.frame


{-| A decoder whose `next` frame is this one.
-}
startAt : Read -> Info -> Int -> Decoder
startAt read fileInfo frame =
    let
        warmUp : Int
        warmUp =
            max 0 (frame - warmUpFrames)

        seekPoint : Int
        seekPoint =
            max 0 (warmUp - reservoirFrames) // seekGap

        pos : Int
        pos =
            List.drop seekPoint fileInfo.seekPoints |> List.head |> Maybe.withDefault 0
    in
    Decoder
        { info = fileInfo
        , frame = seekPoint * seekGap
        , pos = pos
        , buffer = { from = pos, bytes = noBytes }
        , like = Nothing
        , reservoir = noBytes
        , left = silentChannel
        , right = silentChannel
        }
        |> passFrames read warmUp
        |> decodeFrames read frame


{-| How many frames to decode before one so that it comes out exactly: a frame of MPEG-1 is
two granules long, one of MPEG-2 one, and the last two granules before it matter.
-}
warmUpFrames : Int
warmUpFrames =
    2


{-| How many frames back a frame's bits can start: up to 511 bytes (255 for MPEG-2) of main
data, and the smallest frames have 11 bytes of it.
-}
reservoirFrames : Int
reservoirFrames =
    24


{-| On to this frame, only keeping the main data of the ones passed.
-}
passFrames : Read -> Int -> Decoder -> Decoder
passFrames read to (Decoder decoder) =
    if decoder.frame >= to then
        Decoder decoder

    else
        case nextFrame read decoder.like decoder.pos decoder.buffer of
            Just found ->
                passFrames read
                    to
                    (Decoder
                        { decoder
                            | frame = decoder.frame + 1
                            , pos = found.end
                            , buffer = found.buffer
                            , like = Just found.header
                            , reservoir = lastBytes (join decoder.reservoir found.main)
                        }
                    )

            Nothing ->
                Decoder decoder


decodeFrames : Read -> Int -> Decoder -> Decoder
decodeFrames read to decoder =
    if position decoder >= to then
        decoder

    else
        case next read decoder of
            Just ( _, after ) ->
                decodeFrames read to after

            Nothing ->
                decoder


{-| A frame's header, side information (which says how the rest is coded) and main data.
-}
nextFrame : Read -> Maybe Header -> Int -> Buffer -> Maybe { header : Header, side : Bytes, main : Bytes, end : Int, buffer : Buffer }
nextFrame read like pos buffer =
    findFrame read like pos buffer
        |> Maybe.andThen
            (\found ->
                let
                    end : Int
                    end =
                        found.at + found.header.size

                    -- With all of the frame, or what there is of it at the end of the file.
                    whole : Buffer
                    whole =
                        if end <= found.buffer.from + Bytes.width found.buffer.bytes then
                            found.buffer

                        else
                            { from = found.at, bytes = read found.at (found.at + bufferSize) }

                    sideAt : Int
                    sideAt =
                        found.at
                            - whole.from
                            + (if found.header.checksum then
                                6

                               else
                                4
                              )

                    side : Int
                    side =
                        sideInfoSize found.header
                in
                Bytes.Decode.decode
                    (Bytes.Decode.map3
                        (\_ sideBytes main -> { header = found.header, side = sideBytes, main = main, end = end, buffer = whole })
                        (Bytes.Decode.bytes sideAt)
                        (Bytes.Decode.bytes side)
                        (Bytes.Decode.bytes (max 0 (min (end - whole.from) (Bytes.width whole.bytes) - sideAt - side)))
                    )
                    whole.bytes
            )


noBytes : Bytes
noBytes =
    Bytes.Encode.encode (Bytes.Encode.sequence [])


join : Bytes -> Bytes -> Bytes
join first second =
    Bytes.Encode.encode (Bytes.Encode.sequence [ Bytes.Encode.bytes first, Bytes.Encode.bytes second ])


{-| As many bytes as a later frame can want of the ones before it.
-}
lastBytes : Bytes -> Bytes
lastBytes bytes =
    dropBytes (Bytes.width bytes - 511) bytes


dropBytes : Int -> Bytes -> Bytes
dropBytes count bytes =
    if count <= 0 then
        bytes

    else
        Bytes.Decode.decode (Bytes.Decode.map2 (\_ rest -> rest) (Bytes.Decode.bytes count) (Bytes.Decode.bytes (Bytes.width bytes - count))) bytes
            |> Maybe.withDefault noBytes


{-| The next frame's samples (from -1 to 1, or a little past them), the channels
interleaved, and the decoder after it; Nothing at the end of the file. A frame that is
broken, or whose first bits are missing, is silent.
-}
next : Read -> Decoder -> Maybe ( FlatArray Float, Decoder )
next read (Decoder decoder) =
    if decoder.frame >= decoder.info.frames then
        Nothing

    else
        nextFrame read decoder.like decoder.pos decoder.buffer
            |> Maybe.map
                (\found ->
                    let
                        all : Bytes
                        all =
                            join decoder.reservoir found.main

                        header : Header
                        header =
                            found.header

                        side : SideInfo
                        side =
                            readSideInfo header (bitWords found.side)

                        start : Int
                        start =
                            Bytes.width decoder.reservoir - side.mainDataBegin

                        words : FlatArray Int
                        words =
                            bitWords all

                        spectra : List ( Spectrum, Spectrum )
                        spectra =
                            if start < 0 then
                                List.map (\_ -> ( silentSpectrum, silentSpectrum )) side.granules

                            else
                                readGranules header words (8 * Bytes.width all) (8 * start) side.granules FlatArray.empty FlatArray.empty []

                        go : List ( Spectrum, Spectrum ) -> Channel -> Channel -> List (FlatArray Float) -> ( FlatArray Float, Decoder )
                        go granules left right done =
                            case granules of
                                ( leftSpectrum, rightSpectrum ) :: rest ->
                                    let
                                        ( leftSamples, leftAfter ) =
                                            synthesize leftSpectrum left
                                    in
                                    if header.channels == 1 then
                                        go rest leftAfter right (leftSamples :: done)

                                    else
                                        let
                                            ( rightSamples, rightAfter ) =
                                                synthesize rightSpectrum right
                                        in
                                        go rest leftAfter rightAfter (interleave leftSamples rightSamples :: done)

                                [] ->
                                    ( List.foldl FlatArray.append FlatArray.empty done
                                    , Decoder
                                        { decoder
                                            | frame = decoder.frame + 1
                                            , pos = found.end
                                            , buffer = found.buffer
                                            , like = Just header
                                            , reservoir = lastBytes all
                                            , left = left
                                            , right = right
                                        }
                                    )
                    in
                    go spectra decoder.left decoder.right []
                )


interleave : FlatArray Float -> FlatArray Float -> FlatArray Float
interleave left right =
    FlatArray.initialize (2 * FlatArray.length left)
        (\i ->
            if Bitwise.and i 1 == 0 then
                number (Bitwise.shiftRightBy 1 i) left

            else
                number (Bitwise.shiftRightBy 1 i) right
        )



-- BITS


at : Int -> FlatArray Int -> Int
at i array =
    FlatArray.get i array |> Maybe.withDefault 0


number : Int -> FlatArray Float -> Float
number i array =
    FlatArray.get i array |> Maybe.withDefault 0


{-| Bytes as 16-bit words, the first byte the high one, for `peek`.
-}
bitWords : Bytes -> FlatArray Int
bitWords bytes =
    let
        words : FlatArray Int
        words =
            ByteWords.fromBytes bytes
    in
    FlatArray.initialize (2 * FlatArray.length words)
        (\i ->
            let
                word : Int
                word =
                    Bitwise.shiftRightZfBy (16 * Bitwise.and i 1) (at (Bitwise.shiftRightBy 1 i) words)
            in
            256 * Bitwise.and 255 word + Bitwise.and 255 (Bitwise.shiftRightZfBy 8 word)
        )


{-| `n` bits (at most 16) from this bit on, the first the highest.
-}
peek : FlatArray Int -> Int -> Int -> Int
peek words pos n =
    let
        k : Int
        k =
            Bitwise.shiftRightBy 4 pos
    in
    Bitwise.and (Bitwise.shiftLeftBy n 1 - 1)
        (Bitwise.shiftRightZfBy (32 - Bitwise.and pos 15 - n) (at k words * 65536 + at (k + 1) words))



-- SIDE INFORMATION


type alias SideInfo =
    { -- How many bytes before the frame's own main data its bits start
      mainDataBegin : Int
    , granules : List ( Part, Part )
    }


{-| How one channel's part of a granule is coded.
-}
type alias Part =
    { bits : Int
    , bigValues : Int
    , globalGain : Int
    , scaleFactorCompress : Int
    , -- 0 for a long block, 1 one before short ones, 2 for three short ones, 3 one after
      blockType : Int
    , mixed : Bool
    , tables : ( Int, Int, Int )
    , -- Where the second and third parts of the big values start, with tables of their own
      regions : ( Int, Int )
    , subblockGain : ( Int, Int, Int )
    , preflag : Bool
    , -- How much quieter a scale factor of 1 makes a band, in quarters of a factor of 2
      scaleFactorStep : Int
    , countTable : Int
    , -- Which of the four groups of scale factors are the first granule's
      shared : Int
    }


readSideInfo : Header -> FlatArray Int -> SideInfo
readSideInfo header words =
    let
        mono : Bool
        mono =
            header.channels == 1

        part : Int -> Int -> Part
        part pos shared =
            readPart header words pos shared
    in
    if header.version == 1 then
        let
            shareAt : Int
            shareAt =
                if mono then
                    14

                else
                    12

            partsAt : Int
            partsAt =
                shareAt + 4 * header.channels

            granule : Int -> ( Part, Part )
            granule i =
                let
                    first : Part
                    first =
                        part (partsAt + 59 * header.channels * i) (i * peek words shareAt 4)
                in
                ( first
                , if mono then
                    first

                  else
                    part (partsAt + 59 * (2 * i + 1)) (i * peek words (shareAt + 4) 4)
                )
        in
        { mainDataBegin = peek words 0 9, granules = [ granule 0, granule 1 ] }

    else
        let
            partsAt : Int
            partsAt =
                8 + header.channels

            first : Part
            first =
                part partsAt 0
        in
        { mainDataBegin = peek words 0 8
        , granules =
            [ ( first
              , if mono then
                    first

                else
                    part (partsAt + 63) 0
              )
            ]
        }


readPart : Header -> FlatArray Int -> Int -> Int -> Part
readPart header words pos shared =
    let
        compressBits : Int
        compressBits =
            if header.version == 1 then
                4

            else
                9

        -- After the fields every part has.
        rest : Int
        rest =
            pos + 29 + compressBits

        switched : Bool
        switched =
            peek words rest 1 == 1

        blockType : Int
        blockType =
            if switched then
                peek words (rest + 1) 2

            else
                0

        mixed : Bool
        mixed =
            switched && blockType == 2 && peek words (rest + 3) 1 == 1

        end : Int
        end =
            rest + 23

        ( preflag, endFlags ) =
            if header.version == 1 then
                ( peek words end 1 == 1, end + 1 )

            else
                ( False, end )

        regionStart : Int -> Int
        regionStart band =
            List.sum (List.take band (bandWidths header.rate longBands))
    in
    { bits = peek words pos 12
    , bigValues = peek words (pos + 12) 9
    , globalGain = peek words (pos + 21) 8
    , scaleFactorCompress = peek words (pos + 29) compressBits
    , blockType = blockType
    , mixed = mixed
    , tables =
        if switched then
            ( peek words (rest + 4) 5, peek words (rest + 9) 5, 0 )

        else
            ( peek words (rest + 1) 5, peek words (rest + 6) 5, peek words (rest + 11) 5 )
    , regions =
        if switched then
            ( if header.rate == 8 then
                if blockType == 2 then
                    72

                else
                    108

              else if header.version == 1 || blockType == 2 then
                36

              else
                54
            , 576
            )

        else
            let
                first : Int
                first =
                    peek words (rest + 16) 4 + 1
            in
            ( regionStart first, regionStart (first + peek words (rest + 20) 3 + 1) )
    , subblockGain =
        if switched then
            ( peek words (rest + 14) 3, peek words (rest + 17) 3, peek words (rest + 20) 3 )

        else
            ( 0, 0, 0 )
    , preflag = preflag
    , scaleFactorStep = 2 + 2 * peek words endFlags 1
    , countTable = peek words (endFlags + 1) 1
    , shared = shared
    }



-- BANDS


{-| How many lines each scale factor is for, in a long block, by the header's `rate`.
-}
longBands : Array (List Int)
longBands =
    let
        most : List Int
        most =
            [ 6, 6, 6, 6, 6, 6, 8, 10, 12, 14, 16, 20, 24, 28, 32, 38, 46, 52, 60, 68, 58, 54 ]
    in
    Array.fromList
        [ [ 4, 4, 4, 4, 4, 4, 6, 6, 8, 8, 10, 12, 16, 20, 24, 28, 34, 42, 50, 54, 76, 158 ]
        , [ 4, 4, 4, 4, 4, 4, 6, 6, 6, 8, 10, 12, 16, 18, 22, 28, 34, 40, 46, 54, 54, 192 ]
        , [ 4, 4, 4, 4, 4, 4, 6, 6, 8, 10, 12, 16, 20, 24, 30, 38, 46, 56, 68, 84, 102, 26 ]
        , most
        , [ 6, 6, 6, 6, 6, 6, 8, 10, 12, 14, 16, 18, 22, 26, 32, 38, 46, 54, 62, 70, 76, 36 ]
        , most
        , most
        , most
        , [ 12, 12, 12, 12, 12, 12, 16, 20, 24, 28, 32, 40, 48, 56, 64, 76, 90, 2, 2, 2, 2, 2 ]
        ]


{-| The same in each of a granule's three short blocks.
-}
shortBands : Array (List Int)
shortBands =
    let
        most : List Int
        most =
            [ 4, 4, 4, 6, 8, 10, 12, 14, 18, 24, 30, 40, 18 ]
    in
    Array.fromList
        [ [ 4, 4, 4, 4, 6, 8, 10, 12, 14, 18, 22, 30, 56 ]
        , [ 4, 4, 4, 4, 6, 6, 10, 12, 14, 16, 20, 26, 66 ]
        , [ 4, 4, 4, 4, 6, 8, 12, 16, 20, 26, 34, 42, 12 ]
        , [ 4, 4, 4, 6, 6, 8, 10, 14, 18, 26, 32, 42, 18 ]
        , [ 4, 4, 4, 6, 8, 10, 12, 14, 18, 24, 32, 44, 12 ]
        , most
        , most
        , most
        , [ 8, 8, 8, 12, 16, 20, 24, 28, 36, 2, 2, 2, 26 ]
        ]


bandWidths : Int -> Array (List Int) -> List Int
bandWidths rate bands =
    Array.get rate bands |> Maybe.withDefault []


{-| The bands of a part in the order its lines are coded: the long ones, then each short one
once for each of the three blocks (`window` 0 to 2; -1 for a long one).
-}
type alias Band =
    { width : Int, window : Int }


partBands : Header -> Part -> List Band
partBands header part =
    let
        long : List Band
        long =
            bandWidths header.rate longBands |> List.map (\width -> { width = width, window = -1 })
    in
    if part.blockType /= 2 then
        long

    else
        let
            short : List Int -> List Band
            short widths =
                List.concatMap (\width -> [ { width = width, window = 0 }, { width = width, window = 1 }, { width = width, window = 2 } ]) widths
        in
        if part.mixed then
            List.take (mixedLongBands header) long ++ short (List.drop 3 (bandWidths header.rate shortBands))

        else
            short (bandWidths header.rate shortBands)


{-| How many bands of a mixed block are long.
-}
mixedLongBands : Header -> Int
mixedLongBands header =
    if header.version == 1 then
        8

    else if header.rate == 8 then
        3

    else
        6



-- SCALE FACTORS


{-| The scale factors of a part's bands, in the bands' order, the last of them left out when
they have none; where its lines' codes start; and, for MPEG-2's intensity stereo, the
largest value each could have had, which there means "none".
-}
type alias ScaleFactors =
    { factors : FlatArray Int, largest : FlatArray Int, end : Int, preflag : Bool }


readScaleFactors : Header -> Bool -> Part -> FlatArray Int -> FlatArray Int -> Int -> ScaleFactors
readScaleFactors header intensityRight part words before pos =
    let
        read : List ( Int, Int ) -> Int -> List Int -> List Int -> ( List Int, List Int, Int )
        read counts place factors largest =
            case counts of
                ( count, bits ) :: rest ->
                    if count <= 0 then
                        read rest place factors largest

                    else
                        read (( count - 1, bits ) :: rest)
                            (place + bits)
                            (peek words place bits :: factors)
                            ((Bitwise.shiftLeftBy bits 1 - 1) :: largest)

                [] ->
                    ( List.reverse factors, List.reverse largest, place )

        result : Bool -> ( List Int, List Int, Int ) -> ScaleFactors
        result preflag ( factors, largest, end ) =
            { factors = FlatArray.fromList factors, largest = FlatArray.fromList largest, end = end, preflag = preflag }
    in
    if header.version == 1 then
        let
            firstBits : Int
            firstBits =
                at part.scaleFactorCompress firstScaleFactorBits

            secondBits : Int
            secondBits =
                at part.scaleFactorCompress secondScaleFactorBits
        in
        if part.blockType == 2 then
            result part.preflag
                (read
                    [ ( if part.mixed then
                            17

                        else
                            18
                      , firstBits
                      )
                    , ( 18, secondBits )
                    ]
                    pos
                    []
                    []
                )

        else
            let
                -- Each group is read, or is the first granule's again.
                group : ( Int, Int, Int ) -> ( List Int, Int ) -> ( List Int, Int )
                group ( index, count, bits ) ( done, place ) =
                    if Bitwise.and part.shared (Bitwise.shiftRightBy index 8) /= 0 then
                        ( done ++ List.map (\i -> at (List.length done + i) before) (List.range 0 (count - 1)), place )

                    else
                        let
                            ( factors, _, end ) =
                                read [ ( count, bits ) ] place [] []
                        in
                        ( done ++ factors, end )

                ( all, after ) =
                    List.foldl group ( [], pos ) [ ( 0, 6, firstBits ), ( 1, 5, firstBits ), ( 2, 5, secondBits ), ( 3, 5, secondBits ) ]
            in
            result part.preflag ( all, [], after )

    else
        let
            compress : Int
            compress =
                part.scaleFactorCompress

            half : Int
            half =
                compress // 2

            ( table, bitsEach ) =
                if intensityRight then
                    if half < 180 then
                        ( 3, [ half // 36, modBy 36 half // 6, modBy 6 half, 0 ] )

                    else if half < 244 then
                        ( 4, [ Bitwise.and 3 ((half - 180) // 16), Bitwise.and 3 ((half - 180) // 4), Bitwise.and 3 (half - 180), 0 ] )

                    else
                        ( 5, [ (half - 244) // 3, modBy 3 (half - 244), 0, 0 ] )

                else if compress < 400 then
                    ( 0, [ compress // 80, modBy 5 (compress // 16), modBy 4 (compress // 4), modBy 4 compress ] )

                else if compress < 500 then
                    ( 1, [ (compress - 400) // 20, modBy 5 ((compress - 400) // 4), modBy 4 (compress - 400), 0 ] )

                else
                    ( 2, [ (compress - 500) // 3, modBy 3 (compress - 500), 0, 0 ] )

            kind : Int
            kind =
                if part.blockType /= 2 then
                    0

                else if part.mixed then
                    2

                else
                    1

            counts : List Int
            counts =
                Array.get (3 * table + kind) lowScaleFactorCounts |> Maybe.withDefault []
        in
        result (table == 2) (read (List.map2 Tuple.pair counts bitsEach) pos [] [])


firstScaleFactorBits : FlatArray Int
firstScaleFactorBits =
    FlatArray.fromList [ 0, 0, 0, 0, 3, 1, 1, 1, 2, 2, 2, 3, 3, 3, 4, 4 ]


secondScaleFactorBits : FlatArray Int
secondScaleFactorBits =
    FlatArray.fromList [ 0, 1, 2, 3, 0, 1, 2, 3, 1, 2, 3, 1, 2, 3, 2, 3 ]


{-| For MPEG-2: how many scale factors have each number of bits, in long, short and mixed
blocks, for each way of coding them.
-}
lowScaleFactorCounts : Array (List Int)
lowScaleFactorCounts =
    Array.fromList
        [ [ 6, 5, 5, 5 ]
        , [ 9, 9, 9, 9 ]
        , [ 6, 9, 9, 9 ]
        , [ 6, 5, 7, 3 ]
        , [ 9, 9, 12, 6 ]
        , [ 6, 9, 12, 6 ]
        , [ 11, 10, 0, 0 ]
        , [ 18, 18, 0, 0 ]
        , [ 15, 18, 0, 0 ]
        , [ 7, 7, 7, 0 ]
        , [ 12, 12, 12, 0 ]
        , [ 6, 15, 12, 0 ]
        , [ 6, 6, 6, 3 ]
        , [ 12, 9, 9, 6 ]
        , [ 6, 12, 9, 6 ]
        , [ 8, 8, 5, 0 ]
        , [ 15, 12, 9, 0 ]
        , [ 6, 18, 9, 0 ]
        ]


{-| What `preflag` adds to the scale factors of the highest bands.
-}
preEmphasis : FlatArray Int
preEmphasis =
    FlatArray.fromList [ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3, 3, 2, 0 ]



-- A GRANULE'S LINES


{-| One channel's 576 frequency lines, in the order they are coded, of which those from
`used` on are 0.
-}
type alias Spectrum =
    { lines : FlatArray Float
    , used : Int
    , blockType : Int
    , -- How many of the 32 bands have long blocks
      longBlocks : Int
    }


silentSpectrum : Spectrum
silentSpectrum =
    { lines = FlatArray.empty, used = 0, blockType = 0, longBlocks = 32 }


readGranules : Header -> FlatArray Int -> Int -> Int -> List ( Part, Part ) -> FlatArray Int -> FlatArray Int -> List ( Spectrum, Spectrum ) -> List ( Spectrum, Spectrum )
readGranules header words total pos parts leftBefore rightBefore done =
    case parts of
        ( leftPart, rightPart ) :: rest ->
            let
                ( left, leftFactors ) =
                    readLines header False leftPart words total leftBefore pos

                rightPos : Int
                rightPos =
                    pos + leftPart.bits
            in
            if header.channels == 1 then
                readGranules header words total rightPos rest leftFactors.factors rightBefore (( finishLines header leftPart left, silentSpectrum ) :: done)

            else
                let
                    ( right, rightFactors ) =
                        readLines header header.intensity rightPart words total rightBefore rightPos

                    ( leftOut, rightOut ) =
                        stereo header rightPart rightFactors left right
                in
                readGranules header
                    words
                    total
                    (rightPos + rightPart.bits)
                    rest
                    leftFactors.factors
                    rightFactors.factors
                    (( finishLines header leftPart leftOut, finishLines header rightPart rightOut ) :: done)

        [] ->
            List.reverse done


{-| The lines of a part, scaled.
-}
readLines : Header -> Bool -> Part -> FlatArray Int -> Int -> FlatArray Int -> Int -> ( FlatArray Float, ScaleFactors )
readLines header intensityRight part words total before pos =
    let
        factors : ScaleFactors
        factors =
            readScaleFactors header intensityRight part words before pos

        end : Int
        end =
            pos + part.bits

        gain : Int -> Band -> ( Int, Float )
        gain index band =
            let
                factor : Int
                factor =
                    at index factors.factors
                        + (if factors.preflag && band.window < 0 then
                            at index preEmphasis

                           else
                            0
                          )

                ( firstGain, secondGain, thirdGain ) =
                    part.subblockGain

                blockGain : Int
                blockGain =
                    case band.window of
                        0 ->
                            firstGain

                        1 ->
                            secondGain

                        2 ->
                            thirdGain

                        _ ->
                            0
            in
            ( band.width, 2 ^ (toFloat (part.globalGain - 210 - 8 * blockGain - part.scaleFactorStep * factor) / 4) )

        gains : List ( Int, Float )
        gains =
            List.indexedMap gain (partBands header part)

        ( firstRegion, secondRegion ) =
            part.regions

        ( firstTable, secondTable, thirdTable ) =
            part.tables

        big : Int
        big =
            min 576 (2 * part.bigValues)
    in
    if end > total then
        ( FlatArray.empty, factors )

    else
        ( { pos = factors.end, index = 0, left = 0, gain = 0, bands = gains, lines = [] }
            |> readPairs words (codeTable firstTable) (escapeBits firstTable) (min big firstRegion)
            |> readPairs words (codeTable secondTable) (escapeBits secondTable) (min big secondRegion)
            |> readPairs words (codeTable thirdTable) (escapeBits thirdTable) big
            |> readQuads words part.countTable end
        , factors
        )


{-| While reading lines: the bit and the line it is at, how many lines are left in its band,
the band's gain, the bands after it, and the lines so far, last first.
-}
type alias Lines =
    { pos : Int, index : Int, left : Int, gain : Float, bands : List ( Int, Float ), lines : List Float }


{-| The big values, two lines to a code, up to line `end`.
-}
readPairs : FlatArray Int -> CodeTable -> Int -> Int -> Lines -> Lines
readPairs words table escape end state =
    if state.index >= end then
        state

    else if state.left <= 0 then
        case state.bands of
            ( width, gain ) :: rest ->
                readPairs words table escape end { state | left = width, gain = gain, bands = rest }

            [] ->
                state

    else if FlatArray.isEmpty table.entries then
        -- Table 0: no bits, all zeros.
        readPairs words table escape end { state | index = state.index + 2, left = state.left - 2, lines = 0 :: 0 :: state.lines }

    else
        let
            entry : Int
            entry =
                lookUp words table state.pos

            firstAt : Int
            firstAt =
                state.pos + Bitwise.and 31 entry

            first : Int
            first =
                Bitwise.shiftRightBy 9 entry

            second : Int
            second =
                Bitwise.and 15 (Bitwise.shiftRightBy 5 entry)

            secondAt : Int
            secondAt =
                valueEnd escape first firstAt
        in
        readPairs words
            table
            escape
            end
            { pos = valueEnd escape second secondAt
            , index = state.index + 2
            , left = state.left - 2
            , gain = state.gain
            , bands = state.bands
            , lines = readValue words escape second secondAt state.gain :: readValue words escape first firstAt state.gain :: state.lines
            }


{-| Where the bits after a value's code end: more of it, if it is 15 and its table has
"escapes", and its sign, if it isn't 0.
-}
valueEnd : Int -> Int -> Int -> Int
valueEnd escape value pos =
    if value == 0 then
        pos

    else if value == 15 then
        pos + escape + 1

    else
        pos + 1


readValue : FlatArray Int -> Int -> Int -> Int -> Float -> Float
readValue words escape value pos gain =
    if value == 0 then
        0

    else
        let
            size : Float
            size =
                if value == 15 && escape > 0 then
                    gain * toFloat (15 + peek words pos escape) ^ (4 / 3)

                else
                    gain * number value powers
        in
        if peek words (valueEnd escape value pos - 1) 1 == 1 then
            -size

        else
            size


{-| The numbers up to 15 to the power of 4/3.
-}
powers : FlatArray Float
powers =
    FlatArray.initialize 16 (\i -> toFloat i ^ (4 / 3))


{-| The lines after the big values, all 0, 1 or -1, four to a code, up to bit `end`. The
ones after those are 0, and left out.
-}
readQuads : FlatArray Int -> Int -> Int -> Lines -> FlatArray Float
readQuads words countTable end state =
    let
        entry : Int
        entry =
            if countTable == 1 then
                4 + 32 * (15 - peek words state.pos 4)

            else
                at (peek words state.pos 6) quadCodes

        value : Int
        value =
            Bitwise.shiftRightBy 5 entry

        signsAt : Int
        signsAt =
            state.pos + Bitwise.and 31 entry

        after : Int
        after =
            signsAt + ones value
    in
    if state.pos >= end || after > end || state.index > 572 then
        FlatArray.fromList (List.reverse state.lines)

    else
        let
            one : Int -> Lines -> Lines
            one bit lines =
                let
                    ready : Lines
                    ready =
                        nextBand lines
                in
                if Bitwise.and bit value == 0 then
                    { ready | index = ready.index + 1, left = ready.left - 1, lines = 0 :: ready.lines }

                else
                    { ready
                        | pos = ready.pos + 1
                        , index = ready.index + 1
                        , left = ready.left - 1
                        , lines =
                            (if peek words ready.pos 1 == 1 then
                                -ready.gain

                             else
                                ready.gain
                            )
                                :: ready.lines
                    }
        in
        readQuads words countTable end ({ state | pos = signsAt } |> one 8 |> one 4 |> one 2 |> one 1)


nextBand : Lines -> Lines
nextBand state =
    if state.left > 0 then
        state

    else
        case state.bands of
            ( width, gain ) :: rest ->
                { state | left = width, gain = gain, bands = rest }

            [] ->
                state


{-| How many of the four lowest bits are 1.
-}
ones : Int -> Int
ones value =
    Bitwise.and 1 value + Bitwise.and 1 (Bitwise.shiftRightBy 1 value) + Bitwise.and 1 (Bitwise.shiftRightBy 2 value) + Bitwise.and 1 (Bitwise.shiftRightBy 3 value)



-- STEREO


{-| The left and right lines from what is coded: them, or their sum and difference ("mid" and
"side"), or, for the bands above the last one the right channel has any lines in, only the
left's lines and how much of them each side gets ("intensity"; its scale factors say).
-}
stereo : Header -> Part -> ScaleFactors -> FlatArray Float -> FlatArray Float -> ( FlatArray Float, FlatArray Float )
stereo header part factors left right =
    if header.intensity then
        let
            bands : List Band
            bands =
                partBands header part

            shares : FlatArray ( Float, Float )
            shares =
                intensityShares header part factors bands right
                    |> List.map2 (\band share -> List.repeat band.width share) bands
                    |> List.concat
                    |> FlatArray.fromList

            mix : (Float -> Float -> Float) -> (( Float, Float ) -> Float) -> FlatArray Float
            mix midSide share =
                FlatArray.initialize 576
                    (\i ->
                        case FlatArray.get i shares of
                            Just pair ->
                                if share pair < 0 then
                                    midSide (number i left) (number i right)

                                else
                                    share pair * number i left

                            Nothing ->
                                0
                    )
        in
        if header.midSide then
            ( mix (\mid side -> (mid + side) * sqrtHalf) Tuple.first, mix (\mid side -> (mid - side) * sqrtHalf) Tuple.second )

        else
            ( mix (\l _ -> l) Tuple.first, mix (\_ r -> r) Tuple.second )

    else if header.midSide then
        let
            count : Int
            count =
                max (FlatArray.length left) (FlatArray.length right)
        in
        ( FlatArray.initialize count (\i -> (number i left + number i right) * sqrtHalf)
        , FlatArray.initialize count (\i -> (number i left - number i right) * sqrtHalf)
        )

    else
        ( left, right )


sqrtHalf : Float
sqrtHalf =
    sqrt 0.5


{-| For each band, how much of the left channel's lines the left and right get, or (-1, -1)
when it isn't in intensity stereo.
-}
intensityShares : Header -> Part -> ScaleFactors -> List Band -> FlatArray Float -> List ( Float, Float )
intensityShares header part factors bands right =
    let
        -- The bands, last first, with whether the right channel has any lines in them.
        filled : List { index : Int, window : Int, any : Bool }
        filled =
            List.foldl
                (\band ( index, start, done ) ->
                    ( index + 1
                    , start + band.width
                    , { index = index
                      , window = band.window
                      , any = FlatArray.slice start (start + band.width) right |> FlatArray.foldl (\x any -> any || x /= 0) False
                      }
                        :: done
                    )
                )
                ( 0, 0, [] )
                bands
                |> (\( _, _, done ) -> done)

        count : Int
        count =
            List.length bands

        -- The last band has no scale factor, and uses that of the one before it.
        factorIndex : Int -> Int -> Int
        factorIndex index window =
            if window < 0 then
                min index (count - 2)

            else if index >= count - 3 then
                index - 3

            else
                index

        share : Int -> Int -> ( Float, Float )
        share index window =
            let
                place : Int
                place =
                    at (factorIndex index window) factors.factors
            in
            if header.version == 1 then
                if place >= 7 then
                    notShared

                else if place == 6 then
                    ( 1, 0 )

                else
                    let
                        ratio : Float
                        ratio =
                            tan (toFloat place * pi / 12)
                    in
                    ( ratio / (1 + ratio), 1 / (1 + ratio) )

            else if place == (FlatArray.get (factorIndex index window) factors.largest |> Maybe.withDefault -1) then
                notShared

            else
                let
                    quieter : Float
                    quieter =
                        2 ^ (-(toFloat ((place + 1) // 2) * toFloat (1 + Bitwise.and 1 part.scaleFactorCompress)) / 4)
                in
                if Bitwise.and 1 place == 1 then
                    ( quieter, 1 )

                else
                    ( 1, quieter )

        -- Down from the last band: in each short block, and in the long ones, until one that
        -- has lines.
        go : List { index : Int, window : Int, any : Bool } -> { long : Bool, first : Bool, second : Bool, third : Bool } -> List ( Float, Float ) -> List ( Float, Float )
        go rest found done =
            case rest of
                band :: lower ->
                    let
                        now : { long : Bool, first : Bool, second : Bool, third : Bool }
                        now =
                            case band.window of
                                0 ->
                                    { found | first = found.first || band.any }

                                1 ->
                                    { found | second = found.second || band.any }

                                2 ->
                                    { found | third = found.third || band.any }

                                _ ->
                                    { found | long = found.long || found.first || found.second || found.third || band.any }

                        reached : Bool
                        reached =
                            case band.window of
                                0 ->
                                    now.first

                                1 ->
                                    now.second

                                2 ->
                                    now.third

                                _ ->
                                    now.long
                    in
                    go lower
                        now
                        ((if reached then
                            notShared

                          else
                            share band.index band.window
                         )
                            :: done
                        )

                [] ->
                    done
    in
    go filled { long = False, first = False, second = False, third = False } []


notShared : ( Float, Float )
notShared =
    ( -1, -1 )


{-| Lines ready for `synthesize`: those of short blocks put in order of frequency, three at a
time, and the long blocks' bands mixed a little at their edges, which undoes what the
encoder did to keep them apart.
-}
finishLines : Header -> Part -> FlatArray Float -> Spectrum
finishLines header part lines =
    let
        count : Int
        count =
            FlatArray.length lines
    in
    if part.blockType == 2 then
        let
            ordered : FlatArray Float
            ordered =
                FlatArray.map (\from -> number from lines)
                    (if part.mixed then
                        FlatArray.fromList (blockOrder header part)

                     else
                        Array.get header.rate shortOrders |> Maybe.withDefault FlatArray.empty
                    )
        in
        if part.mixed then
            { lines =
                FlatArray.initialize 576
                    (\i ->
                        if i >= 10 && i < 26 then
                            smooth ordered i

                        else
                            number i ordered
                    )
            , used = 576
            , blockType = 2
            , longBlocks = 2
            }

        else
            { lines = ordered
            , used =
                if count == 0 then
                    0

                else
                    576
            , blockType = 2
            , longBlocks = 0
            }

    else
        let
            used : Int
            used =
                if count == 0 then
                    0

                else
                    -- As far as `smooth` spreads the last one.
                    min 576 (count + 15)
        in
        { lines = FlatArray.initialize used (smooth lines), used = used, blockType = part.blockType, longBlocks = 32 }


{-| Line `i` with some of the one as far on the other side of the edge between two bands.
-}
smooth : FlatArray Float -> Int -> Float
smooth lines i =
    let
        inBand : Int
        inBand =
            modBy 18 i
    in
    if inBand < 8 && i >= 18 then
        number i lines * number inBand smoothKeep + number (i - 2 * inBand - 1) lines * number inBand smoothMix

    else if inBand >= 10 && i < 558 then
        number i lines * number (17 - inBand) smoothKeep - number (i + 35 - 2 * inBand) lines * number (17 - inBand) smoothMix

    else
        number i lines


smoothing : List Float
smoothing =
    [ -0.6, -0.535, -0.33, -0.185, -0.095, -0.041, -0.0142, -0.0037 ]


smoothKeep : FlatArray Float
smoothKeep =
    FlatArray.fromList (List.map (\c -> 1 / sqrt (1 + c * c)) smoothing)


smoothMix : FlatArray Float
smoothMix =
    FlatArray.fromList (List.map (\c -> c / sqrt (1 + c * c)) smoothing)


{-| For each line in order of frequency (and then the short block it is of), where it is among
the coded ones: each band has all its lines of the first short block, then the second's.
-}
blockOrder : Header -> Part -> List Int
blockOrder header part =
    let
        go : Int -> List Band -> List Int
        go start bands =
            case bands of
                band :: rest ->
                    if band.window < 0 then
                        List.range start (start + band.width - 1) ++ go (start + band.width) rest

                    else
                        List.concatMap (\i -> [ start + i, start + band.width + i, start + 2 * band.width + i ]) (List.range 0 (band.width - 1))
                            ++ go (start + 3 * band.width) (List.drop 2 rest)

                [] ->
                    []
    in
    go 0 (partBands header part)


{-| `blockOrder` for granules of only short blocks, by the header's `rate`.
-}
shortOrders : Array (FlatArray Int)
shortOrders =
    Array.map
        (\widths ->
            List.foldl
                (\width ( start, done ) ->
                    ( start + 3 * width
                    , List.foldl (\i acc -> (start + 2 * width + i) :: (start + width + i) :: (start + i) :: acc) done (List.range 0 (width - 1))
                    )
                )
                ( 0, [] )
                widths
                |> Tuple.second
                |> List.reverse
                |> FlatArray.fromList
        )
        shortBands



-- LINES TO SAMPLES


{-| The 576 samples of a granule: each band's 18 lines become 18 samples of the band
(`longBlock`, `shortBlocks`), and then the 32 bands' samples at each of the 18 times become
32 samples of sound.
-}
synthesize : Spectrum -> Channel -> ( FlatArray Float, Channel )
synthesize spectrum channel =
    let
        ( samples, overlap ) =
            bandSamples spectrum channel.overlap 0 [] []

        bands : FlatArray Float
        bands =
            FlatArray.fromList (List.reverse samples)

        history : FlatArray Float
        history =
            FlatArray.append channel.history (FlatArray.fromList (List.reverse (allCosines bands 0 [])))
    in
    ( FlatArray.initialize 576 (windowed history)
    , { overlap = FlatArray.fromList (List.reverse overlap), history = FlatArray.slice (18 * 32) (33 * 32) history }
    )


{-| Adds each band's samples, and what it leaves for the next granule, to the front of the
lists.
-}
bandSamples : Spectrum -> FlatArray Float -> Int -> List Float -> List Float -> ( List Float, List Float )
bandSamples spectrum before band samples overlap =
    if band >= 32 then
        ( samples, overlap )

    else
        let
            start : Int
            start =
                18 * band
        in
        if start >= spectrum.used then
            -- Nothing but the end of the last granule.
            bandSamples spectrum
                before
                (band + 1)
                (addOld before band 0 samples)
                (0 :: 0 :: 0 :: 0 :: 0 :: 0 :: 0 :: 0 :: 0 :: 0 :: 0 :: 0 :: 0 :: 0 :: 0 :: 0 :: 0 :: 0 :: overlap)

        else
            let
                block : FlatArray Float
                block =
                    if band < spectrum.longBlocks then
                        longBlock spectrum.lines
                            start
                            (if spectrum.blockType == 2 then
                                0

                             else
                                spectrum.blockType
                            )

                    else
                        shortBlocks spectrum.lines start
            in
            bandSamples spectrum
                before
                (band + 1)
                (addBlock before block band 0 samples)
                (addOverlap block 18 overlap)


addOld : FlatArray Float -> Int -> Int -> List Float -> List Float
addOld before band i done =
    if i >= 18 then
        done

    else
        addOld before band (i + 1) (flip band i (number (18 * band + i) before) :: done)


addBlock : FlatArray Float -> FlatArray Float -> Int -> Int -> List Float -> List Float
addBlock before block band i done =
    if i >= 18 then
        done

    else
        addBlock before block band (i + 1) (flip band i (number (18 * band + i) before + number i block) :: done)


addOverlap : FlatArray Float -> Int -> List Float -> List Float
addOverlap block i done =
    if i >= 36 then
        done

    else
        addOverlap block (i + 1) (number i block :: done)


{-| Every other sample of every other band is upside down.
-}
flip : Int -> Int -> Float -> Float
flip band i sample =
    if Bitwise.and 1 (Bitwise.and band i) == 1 then
        -sample

    else
        sample


{-| The 36 samples of a band's long block, in the window of its type: the inverse modified
discrete cosine transform of its 18 lines, split into two transforms of 9 (`cosineNine`).
-}
longBlock : FlatArray Float -> Int -> Int -> FlatArray Float
longBlock lines start blockType =
    let
        line : Int -> Float
        line i =
            number (start + i) lines

        sums : Nine
        sums =
            cosineNine
                { a = -(line 0)
                , b = line 1 + line 2
                , c = -(line 3 + line 4)
                , d = line 5 + line 6
                , e = -(line 7 + line 8)
                , f = line 9 + line 10
                , g = -(line 11 + line 12)
                , h = line 13 + line 14
                , i = -(line 15 + line 16)
                }

        differences : Nine
        differences =
            cosineNine
                { a = line 17
                , b = line 16 - line 15
                , c = line 13 - line 14
                , d = line 12 - line 11
                , e = line 9 - line 10
                , f = line 8 - line 7
                , g = line 5 - line 6
                , h = line 4 - line 3
                , i = line 1 - line 2
                }

        -- The first half of the block is these backwards and upside down, then them; the
        -- second half is `falling`, then it backwards.
        rising : Int -> Float -> Float -> Float
        rising i sum difference =
            sum * number i twiddleCos + difference * number i twiddleSin

        falling : Int -> Float -> Float -> Float
        falling i sum difference =
            sum * number i twiddleSin - difference * number i twiddleCos

        unwindowed : FlatArray Float
        unwindowed =
            FlatArray.fromList
                [ rising 0 sums.a differences.a
                , rising 1 sums.b -differences.b
                , rising 2 sums.c differences.c
                , rising 3 sums.d -differences.d
                , rising 4 sums.e differences.e
                , rising 5 sums.f -differences.f
                , rising 6 sums.g differences.g
                , rising 7 sums.h -differences.h
                , rising 8 sums.i differences.i
                , falling 0 sums.a differences.a
                , falling 1 sums.b -differences.b
                , falling 2 sums.c differences.c
                , falling 3 sums.d -differences.d
                , falling 4 sums.e differences.e
                , falling 5 sums.f -differences.f
                , falling 6 sums.g differences.g
                , falling 7 sums.h -differences.h
                , falling 8 sums.i differences.i
                ]
    in
    FlatArray.initialize 36
        (\i ->
            number (36 * blockType + i) windows
                * (if i < 9 then
                    -(number i unwindowed)

                   else if i < 18 then
                    number (17 - i) unwindowed

                   else if i < 27 then
                    number (i - 9) unwindowed

                   else
                    number (44 - i) unwindowed
                  )
        )


type alias Nine =
    { a : Float, b : Float, c : Float, d : Float, e : Float, f : Float, g : Float, h : Float, i : Float }


{-| The cosine transform (type 3) of 9 numbers: output `n` is `x.a` + the sum over k from 1
to 8 of number k times cos(pi k (2n + 1) / 18).
-}
cosineNine : Nine -> Nine
cosineNine x =
    let
        -- The even ones, which are the same from either end...
        middle : Float
        middle =
            x.a + 0.5 * x.g

        evenOne : Float
        evenOne =
            middle + cos20 * x.c + cos40 * x.e + cos80 * x.i

        evenTwo : Float
        evenTwo =
            x.a - x.g + 0.5 * (x.c - x.e - x.i)

        evenThree : Float
        evenThree =
            middle - cos80 * x.c - cos20 * x.e + cos40 * x.i

        evenFour : Float
        evenFour =
            middle - cos40 * x.c + cos80 * x.e - cos20 * x.i

        evenFive : Float
        evenFive =
            x.a - x.g - x.c + x.e + x.i

        -- ... and the odd ones, which are the opposite.
        middleOdd : Float
        middleOdd =
            cos30 * x.d

        oddOne : Float
        oddOne =
            cos10 * x.b + middleOdd + cos50 * x.f + cos70 * x.h

        oddTwo : Float
        oddTwo =
            cos30 * (x.b - x.f - x.h)

        oddThree : Float
        oddThree =
            cos50 * x.b - middleOdd - cos70 * x.f + cos10 * x.h

        oddFour : Float
        oddFour =
            cos70 * x.b - middleOdd + cos10 * x.f - cos50 * x.h
    in
    { a = evenOne + oddOne
    , b = evenTwo + oddTwo
    , c = evenThree + oddThree
    , d = evenFour + oddFour
    , e = evenFive
    , f = evenFour - oddFour
    , g = evenThree - oddThree
    , h = evenTwo - oddTwo
    , i = evenOne - oddOne
    }


cos10 : Float
cos10 =
    cos (degrees 10)


cos20 : Float
cos20 =
    cos (degrees 20)


cos30 : Float
cos30 =
    cos (degrees 30)


cos40 : Float
cos40 =
    cos (degrees 40)


cos50 : Float
cos50 =
    cos (degrees 50)


cos70 : Float
cos70 =
    cos (degrees 70)


cos80 : Float
cos80 =
    cos (degrees 80)


twiddleCos : FlatArray Float
twiddleCos =
    FlatArray.initialize 9 (\i -> cos (pi * toFloat (2 * i + 19) / 72))


twiddleSin : FlatArray Float
twiddleSin =
    FlatArray.initialize 9 (\i -> sin (pi * toFloat (2 * i + 19) / 72))


{-| The windows of the four types of block, 36 samples each (type 2's is that of one short
block, 12 samples).
-}
windows : FlatArray Float
windows =
    let
        long : Int -> Float
        long i =
            sin (pi / 36 * (toFloat i + 0.5))

        short : Int -> Float
        short i =
            sin (pi / 12 * (toFloat i + 0.5))
    in
    FlatArray.initialize 144
        (\index ->
            let
                i : Int
                i =
                    modBy 36 index
            in
            case index // 36 of
                0 ->
                    long i

                1 ->
                    if i < 18 then
                        long i

                    else if i < 24 then
                        1

                    else if i < 30 then
                        short (i - 18)

                    else
                        0

                2 ->
                    if i < 12 then
                        short i

                    else
                        0

                _ ->
                    if i < 6 then
                        0

                    else if i < 12 then
                        short (i - 6)

                    else if i < 18 then
                        1

                    else
                        long i
        )


{-| The 36 samples of a band's three short blocks, which start 6, 12 and 18 samples in and
are 12 long, overlapping.
-}
shortBlocks : FlatArray Float -> Int -> FlatArray Float
shortBlocks lines start =
    let
        sample : Int -> Int -> Float
        sample window i =
            if i < 0 || i >= 12 then
                0

            else
                number (72 + i) windows
                    * (number (start + window) lines
                        * number (6 * i) shortCosines
                        + number (start + 3 + window) lines
                        * number (6 * i + 1) shortCosines
                        + number (start + 6 + window) lines
                        * number (6 * i + 2) shortCosines
                        + number (start + 9 + window) lines
                        * number (6 * i + 3) shortCosines
                        + number (start + 12 + window) lines
                        * number (6 * i + 4) shortCosines
                        + number (start + 15 + window) lines
                        * number (6 * i + 5) shortCosines
                      )
    in
    FlatArray.initialize 36 (\i -> sample 0 (i - 6) + sample 1 (i - 12) + sample 2 (i - 18))


shortCosines : FlatArray Float
shortCosines =
    FlatArray.initialize 72 (\i -> cos (pi / 24 * toFloat ((2 * (i // 6) + 7) * (2 * modBy 6 i + 1))))



-- BANDS TO SOUND


{-| The `cosines` of the 32 bands at each of the 18 times, added to the front of the list.
-}
allCosines : FlatArray Float -> Int -> List Float -> List Float
allCosines bands time done =
    if time >= 18 then
        done

    else
        allCosines bands (time + 1) (cosines bands time done)


type alias Eight =
    { a : Float, b : Float, c : Float, d : Float, e : Float, f : Float, g : Float, h : Float }


{-| The cosine transform (type 2) of the 32 bands' samples at a time: number n is the sum over
the bands k of sample k times cos(pi n (2k + 1) / 64). Each half of the way down, the sums of
the pairs from either end give the even ones, and their differences (scaled) the odd ones
after adding neighbours.
-}
cosines : FlatArray Float -> Int -> List Float -> List Float
cosines bands time done =
    let
        sum : Int -> Float
        sum k =
            number (18 * k + time) bands + number (18 * (31 - k) + time) bands

        difference : Int -> Float
        difference k =
            (number (18 * k + time) bands - number (18 * (31 - k) + time) bands) * number k halfSecants

        even : Sixteen
        even =
            cosineSixteen
                { a = sum 0, b = sum 1, c = sum 2, d = sum 3, e = sum 4, f = sum 5, g = sum 6, h = sum 7 }
                { a = sum 8, b = sum 9, c = sum 10, d = sum 11, e = sum 12, f = sum 13, g = sum 14, h = sum 15 }

        odd : Sixteen
        odd =
            cosineSixteen
                { a = difference 0, b = difference 1, c = difference 2, d = difference 3, e = difference 4, f = difference 5, g = difference 6, h = difference 7 }
                { a = difference 8, b = difference 9, c = difference 10, d = difference 11, e = difference 12, f = difference 13, g = difference 14, h = difference 15 }

        -- `evens` has numbers 0, 4, 8... of the 32 and `odds` 2, 6, 10...
        ee : Eight
        ee =
            even.evens

        eo : Eight
        eo =
            even.odds

        oe : Eight
        oe =
            odd.evens

        oo : Eight
        oo =
            odd.odds
    in
    oo.h
        :: eo.h
        :: (oe.h + oo.h)
        :: ee.h
        :: (oo.g + oe.h)
        :: eo.g
        :: (oe.g + oo.g)
        :: ee.g
        :: (oo.f + oe.g)
        :: eo.f
        :: (oe.f + oo.f)
        :: ee.f
        :: (oo.e + oe.f)
        :: eo.e
        :: (oe.e + oo.e)
        :: ee.e
        :: (oo.d + oe.e)
        :: eo.d
        :: (oe.d + oo.d)
        :: ee.d
        :: (oo.c + oe.d)
        :: eo.c
        :: (oe.c + oo.c)
        :: ee.c
        :: (oo.b + oe.c)
        :: eo.b
        :: (oe.b + oo.b)
        :: ee.b
        :: (oo.a + oe.b)
        :: eo.a
        :: (oe.a + oo.a)
        :: ee.a
        :: done


type alias Sixteen =
    { evens : Eight, odds : Eight }


{-| The same of 16 numbers, given the first and last eight.
-}
cosineSixteen : Eight -> Eight -> Sixteen
cosineSixteen x y =
    let
        odd : Eight
        odd =
            cosineEight
                ((x.a - y.h) * number 16 halfSecants)
                ((x.b - y.g) * number 17 halfSecants)
                ((x.c - y.f) * number 18 halfSecants)
                ((x.d - y.e) * number 19 halfSecants)
                ((x.e - y.d) * number 20 halfSecants)
                ((x.f - y.c) * number 21 halfSecants)
                ((x.g - y.b) * number 22 halfSecants)
                ((x.h - y.a) * number 23 halfSecants)
    in
    { evens = cosineEight (x.a + y.h) (x.b + y.g) (x.c + y.f) (x.d + y.e) (x.e + y.d) (x.f + y.c) (x.g + y.b) (x.h + y.a)
    , odds = { a = odd.a + odd.b, b = odd.b + odd.c, c = odd.c + odd.d, d = odd.d + odd.e, e = odd.e + odd.f, f = odd.f + odd.g, g = odd.g + odd.h, h = odd.h }
    }


{-| The same of 8 numbers.
-}
cosineEight : Float -> Float -> Float -> Float -> Float -> Float -> Float -> Float -> Eight
cosineEight a b c d e f g h =
    let
        ah =
            a + h

        bg =
            b + g

        cf =
            c + f

        de =
            d + e

        outer =
            ah + de

        inner =
            bg + cf

        outerLess =
            ah - de

        innerLess =
            bg - cf

        one =
            a - h

        two =
            b - g

        three =
            c - f

        four =
            d - e
    in
    { a = outer + inner
    , b = one * cosEighth1 + two * cosEighth3 + three * cosEighth5 + four * cosEighth7
    , c = outerLess * cosEighth2 + innerLess * cosEighth6
    , d = one * cosEighth3 - two * cosEighth7 - three * cosEighth1 - four * cosEighth5
    , e = (outer - inner) * sqrtHalf
    , f = one * cosEighth5 - two * cosEighth1 + three * cosEighth7 + four * cosEighth3
    , g = outerLess * cosEighth6 - innerLess * cosEighth2
    , h = one * cosEighth7 - two * cosEighth5 + three * cosEighth3 - four * cosEighth1
    }


{-| cos(n pi / 16), for the n in the name.
-}
cosEighth1 : Float
cosEighth1 =
    cos (pi / 16)


cosEighth2 : Float
cosEighth2 =
    cos (pi / 8)


cosEighth3 : Float
cosEighth3 =
    cos (3 * pi / 16)


cosEighth5 : Float
cosEighth5 =
    cos (5 * pi / 16)


cosEighth6 : Float
cosEighth6 =
    cos (3 * pi / 8)


cosEighth7 : Float
cosEighth7 =
    cos (7 * pi / 16)


{-| 1 / (2 cos(pi (2k + 1) / 64)) for the 16 first, then 1 / (2 cos(pi (2k + 1) / 32)) for 8.
-}
halfSecants : FlatArray Float
halfSecants =
    FlatArray.initialize 24
        (\i ->
            if i < 16 then
                0.5 / cos (pi * toFloat (2 * i + 1) / 64)

            else
                0.5 / cos (pi * toFloat (2 * (i - 16) + 1) / 32)
        )


{-| Sample `i` of a granule: the last 16 times' `cosines` through a window 512 samples long.
`history` has 15 times before the granule's.
-}
windowed : FlatArray Float -> Int -> Float
windowed history i =
    let
        j : Int
        j =
            Bitwise.and 31 i

        -- The latest time's
        now : Int
        now =
            32 * (15 + Bitwise.shiftRightBy 5 i)

        one : Int
        one =
            now
                + (if j <= 16 then
                    16 + j

                   else
                    48 - j
                  )

        two : Int
        two =
            now - 32 + abs (16 - j)

        w : Int
        w =
            16 * j

        first : Int -> Float
        first k =
            number (one - 64 * k) history * number (w + k) synthesisWindow

        second : Int -> Float
        second k =
            number (two - 64 * k) history * number (w + 8 + k) synthesisWindow

        sum : Float
        sum =
            first 0 + first 1 + first 2 + first 3 + first 4 + first 5 + first 6 + first 7
    in
    (if j == 16 then
        -- Its cosine is 0 (and `one` is the next time's).
        0

     else
        sum
    )
        + second 0
        + second 1
        + second 2
        + second 3
        + second 4
        + second 5
        + second 6
        + second 7


{-| The window in the order `windowed` wants it, with the signs of the cosines it goes with:
for each of the 32 samples, the 8 numbers for the latest, third latest... time, then the 8 for
the times between.
-}
synthesisWindow : FlatArray Float
synthesisWindow =
    let
        half : FlatArray Int
        half =
            FlatArray.fromList halfWindow

        window : Int -> Float
        window i =
            toFloat
                (if i <= 256 then
                    at i half

                 else if Bitwise.and 63 i == 0 then
                    at (512 - i) half

                 else
                    -(at (512 - i) half)
                )
                / 65536
    in
    FlatArray.initialize 512
        (\index ->
            let
                j : Int
                j =
                    index // 16

                k : Int
                k =
                    Bitwise.and 7 index
            in
            if Bitwise.and 8 index == 0 then
                if j < 16 then
                    window (64 * k + j)

                else
                    -(window (64 * k + j))

            else
                -(window (64 * k + 32 + j))
        )


{-| The first half of the standard's synthesis window (its table 3-B.3), times 65536.
-}
halfWindow : List Int
halfWindow =
    [ 0
    , -1
    , -1
    , -1
    , -1
    , -1
    , -1
    , -2
    , -2
    , -2
    , -2
    , -3
    , -3
    , -4
    , -4
    , -5
    , -5
    , -6
    , -7
    , -7
    , -8
    , -9
    , -10
    , -11
    , -13
    , -14
    , -16
    , -17
    , -19
    , -21
    , -24
    , -26
    , -29
    , -31
    , -35
    , -38
    , -41
    , -45
    , -49
    , -53
    , -58
    , -63
    , -68
    , -73
    , -79
    , -85
    , -91
    , -97
    , -104
    , -111
    , -117
    , -125
    , -132
    , -139
    , -147
    , -154
    , -161
    , -169
    , -176
    , -183
    , -190
    , -196
    , -202
    , -208
    , 213
    , 218
    , 222
    , 225
    , 227
    , 228
    , 228
    , 227
    , 224
    , 221
    , 215
    , 208
    , 200
    , 189
    , 177
    , 163
    , 146
    , 127
    , 106
    , 83
    , 57
    , 29
    , -2
    , -36
    , -72
    , -111
    , -153
    , -197
    , -244
    , -294
    , -347
    , -401
    , -459
    , -519
    , -581
    , -645
    , -711
    , -779
    , -848
    , -919
    , -991
    , -1064
    , -1137
    , -1210
    , -1283
    , -1356
    , -1428
    , -1498
    , -1567
    , -1634
    , -1698
    , -1759
    , -1817
    , -1870
    , -1919
    , -1962
    , -2001
    , -2032
    , -2057
    , -2075
    , -2085
    , -2087
    , -2080
    , -2063
    , 2037
    , 2000
    , 1952
    , 1893
    , 1822
    , 1739
    , 1644
    , 1535
    , 1414
    , 1280
    , 1131
    , 970
    , 794
    , 605
    , 402
    , 185
    , -45
    , -288
    , -545
    , -814
    , -1095
    , -1388
    , -1692
    , -2006
    , -2330
    , -2663
    , -3004
    , -3351
    , -3705
    , -4063
    , -4425
    , -4788
    , -5153
    , -5517
    , -5879
    , -6237
    , -6589
    , -6935
    , -7271
    , -7597
    , -7910
    , -8209
    , -8491
    , -8755
    , -8998
    , -9219
    , -9416
    , -9585
    , -9727
    , -9838
    , -9916
    , -9959
    , -9966
    , -9935
    , -9863
    , -9750
    , -9592
    , -9389
    , -9139
    , -8840
    , -8492
    , -8092
    , -7640
    , -7134
    , 6574
    , 5959
    , 5288
    , 4561
    , 3776
    , 2935
    , 2037
    , 1082
    , 70
    , -998
    , -2122
    , -3300
    , -4533
    , -5818
    , -7154
    , -8540
    , -9975
    , -11455
    , -12980
    , -14548
    , -16155
    , -17799
    , -19478
    , -21189
    , -22929
    , -24694
    , -26482
    , -28289
    , -30112
    , -31947
    , -33791
    , -35640
    , -37489
    , -39336
    , -41176
    , -43006
    , -44821
    , -46617
    , -48390
    , -50137
    , -51853
    , -53534
    , -55178
    , -56778
    , -58333
    , -59838
    , -61289
    , -62684
    , -64019
    , -65290
    , -66494
    , -67629
    , -68692
    , -69679
    , -70590
    , -71420
    , -72169
    , -72835
    , -73415
    , -73908
    , -74313
    , -74630
    , -74856
    , -74992
    , 75038
    ]



-- CODES


{-| A table of Huffman codes. The codes, as 19-bit numbers (filled up with zeros at the end),
in order in `starts`; for each, `length + 32 * value` in `entries`; and in `fast`, for each
9 bits, the entry of the code they start with, or 0 when it is longer.
-}
type alias CodeTable =
    { starts : FlatArray Int, entries : FlatArray Int, fast : FlatArray Int }


longestCode : Int
longestCode =
    19


fastBits : Int
fastBits =
    9


lookUp : FlatArray Int -> CodeTable -> Int -> Int
lookUp words table pos =
    let
        fast : Int
        fast =
            at (peek words pos fastBits) table.fast
    in
    if fast > 0 then
        fast

    else
        at (findCode table.starts (1024 * peek words pos fastBits + peek words (pos + fastBits) 10) 0 (FlatArray.length table.starts)) table.entries


{-| The last code (from `low` up to before `high`) not after this one.
-}
findCode : FlatArray Int -> Int -> Int -> Int -> Int
findCode starts code low high =
    if high - low <= 1 then
        low

    else
        let
            middle : Int
            middle =
                (low + high) // 2
        in
        if at middle starts <= code then
            findCode starts code middle high

        else
            findCode starts code low middle


{-| The codes `text` has: for each, in order, its length (a digit in base 32) and its value
(two in base 16). Every bit string starts with one of a table's codes, so the lengths alone
give the codes.
-}
makeTable : String -> CodeTable
makeTable text =
    let
        digit : Char -> Int
        digit char =
            if Char.isDigit char then
                Char.toCode char - 48

            else
                Char.toCode char - 87

        go : List Char -> Int -> List Int -> List Int -> ( List Int, List Int )
        go chars start starts entries =
            case chars of
                length :: high :: low :: rest ->
                    go rest
                        (start + Bitwise.shiftLeftBy (longestCode - digit length) 1)
                        (start :: starts)
                        ((digit length + 32 * (16 * digit high + digit low)) :: entries)

                _ ->
                    ( List.reverse starts, List.reverse entries )

        ( allStarts, allEntries ) =
            go (String.toList text) 0 [] []

        startArray : FlatArray Int
        startArray =
            FlatArray.fromList allStarts

        entryArray : FlatArray Int
        entryArray =
            FlatArray.fromList allEntries
    in
    { starts = startArray
    , entries = entryArray
    , fast =
        FlatArray.initialize (2 ^ fastBits)
            (\bits ->
                let
                    entry : Int
                    entry =
                        at (findCode startArray (1024 * bits) 0 (FlatArray.length startArray)) entryArray
                in
                if Bitwise.and 31 entry <= fastBits then
                    entry

                else
                    0
            )
    }


{-| The table of codes a part's table number means: those from 16 on share two.
-}
codeTable : Int -> CodeTable
codeTable index =
    Dict.get
        (if index >= 24 then
            24

         else if index >= 16 then
            16

         else
            index
        )
        codeTables
        |> Maybe.withDefault { starts = FlatArray.empty, entries = FlatArray.empty, fast = FlatArray.empty }


{-| How many more bits a value of 15 has in this table.
-}
escapeBits : Int -> Int
escapeBits index =
    at index escapes


escapes : FlatArray Int
escapes =
    FlatArray.fromList [ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 6, 8, 10, 13, 4, 5, 6, 7, 8, 9, 11, 13 ]


{-| The codes of four values of 0 or 1 at a time, for each 6 bits.
-}
quadCodes : FlatArray Int
quadCodes =
    let
        table : CodeTable
        table =
            makeTable "60b60f60d60e60760550950650350a50c402401404408100"
    in
    FlatArray.initialize 64 (\bits -> at (findCode table.starts (8192 * bits) 0 16) table.entries)


{-| The standard's tables (its table 3-B.7) of the codes of two values, as `makeTable` reads
them: the first digit of a value is the first of the two.
-}
codeTables : Dict Int CodeTable
codeTables =
    [ ( 1
      , "311301210100"
      )
    , ( 2
      , "622602512521520311301310100"
      )
    , ( 3
      , "622602512521520310211201200"
      )
    , ( 5
      , "833823732631713703730722612621602620311301310100"
      )
    , ( 6
      , "733703623632630513531522502412421420301211310300"
      )
    , ( 7
      , "a55a45a54a53935944925952815851905934850943933824842714741740804823832803713731730722612521602620"
            ++ "411301310100"
      )
    , ( 8
      , "b55b54a45953a35a44925952905815851934943950933824842814741804840823832813831803830622602620412421"
            ++ "211301310200"
      )
    , ( 9
      , "955945835853954905844825852815751734743850804724742733740614641623632513531603630522502412421420"
            ++ "311301310300"
      )
    , ( 10
      , "b77b67b76b57b75b66a47a74a56a65a37a73a46b55b54a63927972a64a07970962a45a35906a53a44817871936926a25"
            ++ "a52915951a34a43816861860905950924942933904814841840823832803713731730722612621602620411301310100"
      )
    , ( 11
      , "a77a67a76a75a66a47a74b57b55a56a65937973946a45a54a35a53827872964907771817870836863860944925952905"
            ++ "815762826806716761851834850943933824842814841804840723732613631703730622521412502520311301310200"
      )
    , ( 12
      , "a77a67976957975966947974965856837973955827872846864817871907970836863845854844906905726762761816"
            ++ "860835853825852715751734743850804724742714633641623632740703630513531522412421502520400311301310"
      )
    , ( 13
      , "jfejfcifdhedgffgefgdfgeegcfgdegbfgfbgcegdchafhe9fecfddgfagcdfbefebf9fff9feafbdfdbf8fff8fccgaeg9e"
            ++ "f8eg7fg7eef7edafadfbcfcbff6e6fee8e5fe9ded9ef5ee7eacebbe4fef4fcafe6ef3d3fe8ded8d2fdf2e6ee9cd0fec9"
            ++ "e5edabe7ded7d4eec8ed6d3edb9e9beaac1fcf1cf0dbade5de4d8cd6dde3ce2d2ed0ec1ece1de0d5ddd5d7cdc7d4dd8b"
            ++ "db8dd4d9ada9d6ccc6c3ddd3d7bc2dcd2c1dcb7d5cdc5d99d7acc3da7d97c4bbd1c0dcd0c8aca8c4ccc4c6bcb6b3cb2c"
            ++ "bc2b5bcb5c89b1cbc1c98c0cbc0cb4c6aca6c79b3bbb3c88c5ab2bca5c69ba4c78c87b94c77c76ab2a1bab1b0bbb0b96"
            ++ "b4ab3aba3b59b95a2aaa2a1aaa1b0ab68aa0b86b49a93b39b58b85b67a29a92b57b75a38a83b66b47b74b56b65b73919"
            ++ "991a09a90a48a84a72b46b64928982918a37a27917971a55a07a70a36a63a45a54a26a62a35881908980916961906960"
            ++ "a53a44925952905815851934943950924942933814741804840823832713731703730722612621602620411401310100"
      )
    , ( 15
      , "dffdefdfeddfceedfddcfdfcddededdbfcfbdcedeccddcafcfacbecebccdcdcc9fcf9ceacbdcdbc8fcf8cccc9ece9c7f"
            ++ "cf7cadcdacbcc6fdaed0fbcbbf6c8ece8c5fc9dbf5b7ebe7bacbcabbbcd9c8db4fbf4b3fbf3bd8be6b2fbf2c6ecf0b1f"
            ++ "bf1b9cbc9b5ebabbbabe5b7dbd7b4ebe4b8cbc8b3eb6dbd6be3b9bbb9b2ebaabe2b1ebe1c0ece0b5dbd5b7cbc7b4db8b"
            ++ "ad4bb8b9aba9b6cbc6b3dad3ad2b2db0da1da7bab7ad1b5cbd0ac5a8aaa8a4cac4a6bab6b99b0ca3cac3a7aaa7aa6bc0"
            ++ "b0b9c2a2ca5bab5a1ca89a98ac1a4bab4a6aa3ba799b3a97a88a2ba5a9b2aa5a1b9b1ab0a69a96a4aaa4a78a87a3a9a3"
            ++ "95999592a9a291a9a1a0aaa0968986949994939993a77a09958985929967976992891919990948984957975938983966"
            ++ "947828882818881974908980956965937973946827872864817855871907970836863845854826862816906960835761"
            ++ "853844725752715751805850734743724742733641714704623632740703613631630522512521502520311401410300"
      )
    , ( 16
      , "befbfebdfbfdbcfbfcbbfbfbaafbfab9fbf9bf8a8fa7faf7a6faf68ffa5faf594f9f49f39f0a3fgcehechddfdefe9gea"
            ++ "gd9eeefedfebebeecdfdcfdbeaeeccfadfdaf7efacecafc9f7de5edbd8f292f90f81f8f1d9eebcecbe8eee8e9dee7ebb"
            ++ "e8ded8e6ede6d9ceabebaee5ed7d4eee4e8cdc8d3ed6ded6e9beb9eaade1dd4eb8ea9d7beb7ed0ce3d0ede0d5ddd5d7c"
            ++ "dc7d4dd8bd9ad6cdc6d3dd5cdc5c0dd8ada8d99d4cdb6d7ac3cd5bd89c1ccc0d98d79be2c2ec1ecd3c2dcd2cd1c3bd97"
            ++ "d88b1dcc4c6bcc3ca7b2ccc2cb5cc1c0cc4bcb4c6aca6bb3c5aca5b2bbb2b1bbb1c0bcb0c69c96c4aca4c78c87ba3c3a"
            ++ "c59b2ac95c68ba1c86c77b94c49c57b67aa2a1ab0aba0b39b93b58b85a29a92b76b09a19a91b90b48b84b75b38b83b66"
            ++ "b28a82b47b74a18a81a80b08b56a37a73b65b46a27a72b64b55a07917971a70a36a63a45a54a26962916961a06a60953"
            ++ "a35a44925952851915905934943950924942933814841904940823832713731803830722612621602620411401310100"
      )
    , ( 24
      , "8ef8fe8df8fd8cf8fc8bf8fb7fa8af89f7f97f888f87f7f776f7f675f7f574f7f473f7f372f7f27f181f8f090fbeebde"
            ++ "bedbcebecbddbbebebbcdbdcbaebeabbdbdbbccb9ebe9badbdabbcbcbb8ebe8b9dbd9b7ebe7bac4ffbcabbbb8dbd8c0e"
            ++ "ce0b0dae6b6eb9cac9a5eabaae5babb7dad7ae4a8cac8b4eb2ea3ea6dad6ae3a9bab9aaaae2a1eae1a5dad5a7cac7a4d"
            ++ "a8bab8ad4a9aaa9a6cac6a3dad3a2dad2a1da7bab7ad1a5cac5a8aaa8a99a4cac4a6bab6bd0b0ca3cac3a7aaa7a2cac2"
            ++ "a5bab5a1ca89a98ac1a4bbc0b0ba3bbb0b0aa1a9b4a6aaa6a79a97ba0b09a909b3988a2ba5a9b2aa5a1bab1a699969a4"
            ++ "a4aa7898793a9a395999592a9a29a1968986977949994939993958985929967976992919991948984957975938983966"
            ++ "928982918947974981a08a80956965917a07a70873937927872846864855871836863845854826862816861906960835"
            ++ "853844825852815905950751834843724742733714741804840723732613631703730622512521602620411401410400"
      )
    ]
        |> List.map (Tuple.mapSecond makeTable)
        |> Dict.fromList
