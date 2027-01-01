module Xm.File exposing
    ( Song, Pattern, Cell, Instrument, Envelope, Sample
    , isXm, title, read, noSong, noCell, noInstrument, noSample, samples
    )

{-| Reads FastTracker 2's XM files: a song's patterns, and the instruments its notes are played
with. What they mean is in Xm/Timeline.elm and Xm/Channel.elm.

Only version 1.04 is read, the one FastTracker 2.00 and everything since writes.

@docs Song, Pattern, Cell, Instrument, Envelope, Sample
@docs isXm, title, read, noSong, noCell, noInstrument, noSample, samples

-}

import Bitwise
import ByteWords
import Bytes exposing (Bytes)
import Bytes.Decode
import FlatArray exposing (FlatArray)
import LargeData exposing (LargeData)


type alias Song =
    { channels : Int
    , -- Whether periods are linear in pitch, or inversely proportional to the frequency, as the Amiga's
      linear : Bool
    , speed : Int
    , bpm : Int
    , -- The patterns in the order they play, and which of these comes after the last
      orders : FlatArray Int
    , restart : Int
    , patterns : FlatArray Pattern
    , instruments : FlatArray Instrument
    }


{-| Its cells row by row, one for each channel.
-}
type alias Pattern =
    { rows : Int, cells : FlatArray Cell }


{-| What one channel does in one row; 0 is nothing. Notes are 1 to 96, and 97 is "key off".
-}
type alias Cell =
    { note : Int, instrument : Int, volume : Int, effect : Int, param : Int }


type alias Instrument =
    { -- Which sample each of the 96 notes plays
      keymap : FlatArray Int
    , samples : FlatArray Sample
    , volumeEnvelope : Maybe Envelope
    , panEnvelope : Maybe Envelope
    , vibratoType : Int
    , vibratoSweep : Int
    , vibratoDepth : Int
    , vibratoRate : Int
    , fadeout : Int
    }


{-| Points (ticks, and a value from 0 to 64), and the points it stays at while the key is down
and loops between.
-}
type alias Envelope =
    { points : FlatArray ( Int, Int ), sustain : Maybe Int, loop : Maybe ( Int, Int ) }


type alias Sample =
    { -- Where its data is in the file, in bytes
      at : Int
    , wide : Bool
    , -- In samples. One that loops ends with its loop.
      length : Int
    , loopStart : Int
    , -- 0 when it doesn't loop
      loopLength : Int
    , -- Whether its loop goes back and forth
      pingPong : Bool
    , volume : Int
    , pan : Int
    , relativeNote : Int
    , -- In 16ths of a semitone, as FastTracker 2 rounds it
      finetune : Int
    }


noSong : Song
noSong =
    { channels = 0
    , linear = True
    , speed = 6
    , bpm = 125
    , orders = FlatArray.empty
    , restart = 0
    , patterns = FlatArray.empty
    , instruments = FlatArray.empty
    }


noInstrument : Instrument
noInstrument =
    { keymap = FlatArray.empty
    , samples = FlatArray.empty
    , volumeEnvelope = Nothing
    , panEnvelope = Nothing
    , vibratoType = 0
    , vibratoSweep = 0
    , vibratoDepth = 0
    , vibratoRate = 0
    , fadeout = 0
    }


noSample : Sample
noSample =
    { at = 0
    , wide = False
    , length = 0
    , loopStart = 0
    , loopLength = 0
    , pingPong = False
    , volume = 0
    , pan = 128
    , relativeNote = 0
    , finetune = 0
    }


isXm : LargeData Bytes -> Bool
isXm bytes =
    Bytes.Decode.decode (Bytes.Decode.string 17) (LargeData.slice 0 17 bytes) == Just "Extended Module: "



-- NUMBERS


{-| A part of the file, whose bytes past the end of it are 0.
-}
part : LargeData Bytes -> Int -> Int -> FlatArray Int
part bytes from size =
    let
        width : Int
        width =
            LargeData.width bytes
    in
    LargeData.slice (min width from) (min width (from + size)) bytes |> ByteWords.fromBytes


u16 : Int -> FlatArray Int -> Int
u16 at words =
    ByteWords.byteAt at words + 256 * ByteWords.byteAt (at + 1) words


u32 : Int -> FlatArray Int -> Int
u32 at words =
    u16 at words + 65536 * u16 (at + 2) words


signed8 : Int -> Int
signed8 byte =
    if byte > 127 then
        byte - 256

    else
        byte



-- THE FILE


read : LargeData Bytes -> Result String Song
read bytes =
    let
        header : FlatArray Int
        header =
            part bytes 0 336

        channels : Int
        channels =
            u16 68 header

        orderCount : Int
        orderCount =
            min 256 (u16 64 header)
    in
    if not (isXm bytes) then
        Err "it isn't an XM file"

    else if u16 58 header /= 0x0104 then
        Err "it is from a version of FastTracker that is too old"

    else if channels < 1 || channels > 128 || orderCount < 1 then
        Err "it is damaged"

    else
        let
            ( patterns, instrumentsAt ) =
                readMany (readPattern bytes channels) (min 256 (u16 70 header)) (60 + u32 60 header) []

            ( instruments, _ ) =
                readMany (readInstrument bytes) (min 256 (u16 72 header)) instrumentsAt []
        in
        Ok
            { channels = channels
            , linear = modBy 2 (u16 74 header) == 1
            , speed = clamp 1 31 (u16 76 header)
            , bpm = clamp 32 255 (u16 78 header)
            , orders = FlatArray.initialize orderCount (\i -> ByteWords.byteAt (80 + i) header)
            , restart =
                if u16 66 header < orderCount then
                    u16 66 header

                else
                    0
            , patterns = patterns
            , instruments = instruments
            }


title : LargeData Bytes -> String
title bytes =
    readText (LargeData.slice 17 37 bytes)


{-| `count` things one after another, and where the last ends.
-}
readMany : (Int -> ( a, Int )) -> Int -> Int -> List a -> ( FlatArray a, Int )
readMany readOne count at done =
    if count <= 0 then
        ( FlatArray.fromList (List.reverse done), at )

    else
        let
            ( one, end ) =
                readOne at
        in
        readMany readOne (count - 1) end (one :: done)


{-| Text of the old DOS kind, filled up with zeros or spaces. Only its ASCII is kept.
-}
readText : Bytes -> String
readText bytes =
    let
        words : FlatArray Int
        words =
            ByteWords.fromBytes bytes
    in
    List.range 0 (Bytes.width bytes - 1)
        |> List.map (\i -> ByteWords.byteAt i words)
        |> List.map
            (\byte ->
                if byte >= 32 && byte < 127 then
                    Char.fromCode byte

                else
                    ' '
            )
        |> String.fromList
        |> String.trim


readPattern : LargeData Bytes -> Int -> Int -> ( Pattern, Int )
readPattern bytes channels at =
    let
        header : FlatArray Int
        header =
            part bytes at 9

        rows : Int
        rows =
            clamp 1 1024 (u16 5 header)

        size : Int
        size =
            u16 7 header

        start : Int
        start =
            at + u32 0 header
    in
    ( { rows = rows
      , cells =
            if size == 0 then
                FlatArray.empty

            else
                FlatArray.fromList (readCells (part bytes start size) size (rows * channels) 0 [])
      }
    , start + size
    )


readCells : FlatArray Int -> Int -> Int -> Int -> List Cell -> List Cell
readCells words size count at done =
    if count <= 0 || at >= size then
        List.reverse done

    else
        let
            first : Int
            first =
                ByteWords.byteAt at words
        in
        if first == 0x80 then
            readCells words size (count - 1) (at + 1) (noCell :: done)

        else
            let
                -- A first byte with the high bit says which of the five are there.
                has : Int
                has =
                    if first >= 128 then
                        first

                    else
                        31

                from : Int
                from =
                    if first >= 128 then
                        at + 1

                    else
                        at

                bit : Int -> Int
                bit i =
                    Bitwise.and 1 (Bitwise.shiftRightZfBy i has)

                -- Where each one's byte is, if it is there
                instrumentAt : Int
                instrumentAt =
                    from + bit 0

                volumeAt : Int
                volumeAt =
                    instrumentAt + bit 1

                effectAt : Int
                effectAt =
                    volumeAt + bit 2

                paramAt : Int
                paramAt =
                    effectAt + bit 3

                field : Int -> Int -> Int
                field i place =
                    if bit i == 1 then
                        ByteWords.byteAt place words

                    else
                        0
            in
            readCells words
                size
                (count - 1)
                (paramAt + bit 4)
                ({ note = field 0 from
                 , instrument = field 1 instrumentAt
                 , volume = field 2 volumeAt
                 , effect = field 3 effectAt
                 , param = field 4 paramAt
                 }
                    :: done
                )


noCell : Cell
noCell =
    { note = 0, instrument = 0, volume = 0, effect = 0, param = 0 }


readInstrument : LargeData Bytes -> Int -> ( Instrument, Int )
readInstrument bytes at =
    let
        size : Int
        size =
            u32 0 (part bytes at 4)

        -- What the header is too short for is 0.
        header : FlatArray Int
        header =
            part bytes at (min 243 size)

        sampleCount : Int
        sampleCount =
            min 32 (u16 27 header)

        sampleHeadersAt : Int
        sampleHeadersAt =
            at + size

        headers : FlatArray Int
        headers =
            part bytes sampleHeadersAt (40 * sampleCount)

        ( samplesRead, end ) =
            readSamples (LargeData.width bytes) headers sampleCount 0 (sampleHeadersAt + 40 * sampleCount) []

        envelope : { points : Int, count : Int, sustain : Int, loop : Int, flags : Int } -> Maybe Envelope
        envelope places =
            let
                flags : Int
                flags =
                    ByteWords.byteAt places.flags header

                count : Int
                count =
                    min 12 (ByteWords.byteAt places.count header)

                loopStart : Int
                loopStart =
                    ByteWords.byteAt places.loop header

                loopEnd : Int
                loopEnd =
                    ByteWords.byteAt (places.loop + 1) header
            in
            if modBy 2 flags == 1 && count > 0 then
                Just
                    { points =
                        FlatArray.initialize
                            count
                            (\i ->
                                ( u16 (places.points + 4 * i) header, min 64 (u16 (places.points + 4 * i + 2) header) )
                            )
                    , sustain =
                        if Bitwise.and 2 flags /= 0 then
                            Just (ByteWords.byteAt places.sustain header)

                        else
                            Nothing
                    , loop =
                        if Bitwise.and 4 flags /= 0 && loopStart <= loopEnd && loopEnd < count then
                            Just ( loopStart, loopEnd )

                        else
                            Nothing
                    }

            else
                Nothing
    in
    if sampleCount == 0 then
        ( noInstrument, at + max 4 size )

    else
        ( { keymap = FlatArray.initialize 96 (\i -> ByteWords.byteAt (33 + i) header)
          , samples = FlatArray.fromList samplesRead
          , volumeEnvelope = envelope { points = 129, count = 225, sustain = 227, loop = 228, flags = 233 }
          , panEnvelope = envelope { points = 177, count = 226, sustain = 230, loop = 231, flags = 234 }
          , vibratoType = ByteWords.byteAt 235 header
          , vibratoSweep = ByteWords.byteAt 236 header
          , vibratoDepth = ByteWords.byteAt 237 header
          , vibratoRate = ByteWords.byteAt 238 header
          , fadeout = u16 239 header
          }
        , end
        )


readSamples : Int -> FlatArray Int -> Int -> Int -> Int -> List Sample -> ( List Sample, Int )
readSamples width headers count index at done =
    if index >= count then
        ( List.reverse done, at )

    else
        let
            start : Int
            start =
                40 * index

            byte : Int -> Int
            byte i =
                ByteWords.byteAt (start + i) headers

            kind : Int
            kind =
                byte 14

            wide : Bool
            wide =
                Bitwise.and 16 kind /= 0

            size : Int
            size =
                u32 start headers

            -- How many bytes of the file there are to a sample. Of stereo ones (OpenMPT's), whose
            -- right side comes after the left, only the left is played.
            perSample : Int
            perSample =
                (if wide then
                    2

                 else
                    1
                )
                    * (if Bitwise.and 32 kind /= 0 then
                        2

                       else
                        1
                      )

            -- Without what the file is too short for.
            length : Int
            length =
                clamp 0 (max 0 (width - at)) size // perSample

            loopStart : Int
            loopStart =
                min length (u32 (start + 4) headers // perSample)

            loopLength : Int
            loopLength =
                if Bitwise.and 3 kind == 0 then
                    0

                else
                    min (length - loopStart) (u32 (start + 8) headers // perSample)
        in
        readSamples width
            headers
            count
            (index + 1)
            (at + size)
            ({ at = at
             , wide = wide
             , length =
                if loopLength > 0 then
                    loopStart + loopLength

                else
                    length
             , loopStart = loopStart
             , loopLength = loopLength
             , pingPong = Bitwise.and 2 kind /= 0
             , volume = min 64 (byte 12)
             , pan = byte 15
             , relativeNote = signed8 (byte 16)
             , finetune = Bitwise.shiftRightBy 3 (signed8 (byte 13))
             }
                :: done
            )


{-| A sample's data, from -1 to 1. The file has the difference from each to the one before.
-}
samples : LargeData Bytes -> Sample -> FlatArray Float
samples bytes sample =
    if sample.wide then
        differences (part bytes sample.at (2 * sample.length)) u16At 65536 sample.length

    else
        differences (part bytes sample.at sample.length) ByteWords.byteAt 256 sample.length


u16At : Int -> FlatArray Int -> Int
u16At i words =
    case FlatArray.get (Bitwise.shiftRightBy 1 i) words of
        Just word ->
            Bitwise.and 65535 (Bitwise.shiftRightZfBy (16 * Bitwise.and i 1) word)

        Nothing ->
            0


differences : FlatArray Int -> (Int -> FlatArray Int -> Int) -> Int -> Int -> FlatArray Float
differences words get range count =
    let
        go : Int -> Int -> List Float -> List Float
        go i before done =
            if i >= count then
                List.reverse done

            else
                let
                    value : Int
                    value =
                        Bitwise.and (range - 1) (before + get i words)
                in
                go (i + 1)
                    value
                    (toFloat
                        (if 2 * value >= range then
                            value - range

                         else
                            value
                        )
                        / toFloat (range // 2)
                        :: done
                    )
    in
    FlatArray.fromList (go 0 0 [])
