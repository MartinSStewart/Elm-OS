module Aac exposing
    ( Info, info
    , State, Channel, silent, samplesPerFrame, decodeFrame
    )

{-| Decodes AAC-LC (ISO 14496-3's General Audio coding), the sound of nearly every MP4 and M4A file, a
frame at a time. Mp4.elm finds the frames in the file, and AudioFile.elm plays them.

HE-AAC adds a description of the high tones to a file with half the samples: that is passed over, so
such a file plays, but dull. Not read: the other kinds of AAC (Main, LTP, xHE-AAC).

@docs Info, info
@docs State, Channel, silent, samplesPerFrame, decodeFrame

-}

import Array exposing (Array)
import Bits
import Bitwise
import Bytes exposing (Bytes)
import CosineTransform
import FlatArray exposing (FlatArray)


{-| What a file says about its frames.
-}
type alias Info =
    { sampleRate : Int
    , -- 1, or 2 also for a file with more, which are mixed together
      channels : Int
    , -- The sample rate's number, by which tables have what goes with it
      rate : Int
    }


{-| Samples of each channel in a frame.
-}
samplesPerFrame : Int
samplesPerFrame =
    1024


{-| Reads an AudioSpecificConfig.
-}
info : Bytes -> Result String Info
info config =
    let
        words : FlatArray Int
        words =
            Bits.bitWords config

        kindAt : Int -> ( Int, Int )
        kindAt pos =
            if Bits.peek words pos 5 == 31 then
                ( 32 + Bits.peek words (pos + 5) 6, pos + 11 )

            else
                ( Bits.peek words pos 5, pos + 5 )

        afterRate : Int -> Int
        afterRate pos =
            if Bits.peek words pos 4 == 15 then
                pos + 28

            else
                pos + 4

        ( firstKind, rateAt ) =
            kindAt 0

        channelsAt : Int
        channelsAt =
            afterRate rateAt

        -- HE-AAC has the sample rate with its high tones, and then the kind of the rest.
        ( kind, detailsAt ) =
            if firstKind == 5 || firstKind == 29 then
                kindAt (afterRate (channelsAt + 4))

            else
                ( firstKind, channelsAt + 4 )

        rate : Int
        rate =
            Bits.peek words rateAt 4

        channels : Int
        channels =
            Bits.peek words channelsAt 4
    in
    if kind /= 2 then
        Err "its sound is a kind of AAC that can't be played yet"

    else if rate > 11 then
        Err "its sound has a sample rate that can't be played yet"

    else if channels == 0 || channels > 7 then
        Err "its sound has channels that can't be played yet"

    else if Bits.peek words detailsAt 1 == 1 then
        Err "its sound has frames of 960 samples, which can't be played yet"

    else
        Ok { sampleRate = at rate sampleRates, channels = min 2 channels, rate = rate }


sampleRates : FlatArray Int
sampleRates =
    FlatArray.fromList [ 96000, 88200, 64000, 48000, 44100, 32000, 24000, 22050, 16000, 12000, 11025, 8000 ]


at : Int -> FlatArray Int -> Int
at i array =
    FlatArray.get i array |> Maybe.withDefault 0


number : Int -> FlatArray Float -> Float
number i array =
    FlatArray.get i array |> Maybe.withDefault 0



-- FRAMES


{-| What a frame leaves for the next one, for each channel in the file's order.
-}
type alias State =
    List Channel


type alias Channel =
    { -- The second half of its last block, which the next one is added to
      overlap : FlatArray Float
    , -- The window's shape: 0 for a sine, 1 for a Kaiser-Bessel one
      shape : Int
    }


silent : State
silent =
    []


silentChannel : Channel
silentChannel =
    { overlap = FlatArray.empty, shape = 0 }


{-| A part of a frame: the lines of one channel, or two.
-}
type alias Element =
    { -- 0 one in the middle (or the only one), 1 a pair, left and right, 3 the low tones
      kind : Int
    , first : Spectrum
    , second : Spectrum
    }


{-| The samples of a frame (from -1 to 1, or a little past them), the channels interleaved, and the state
after it. `index` is the frame's number in the file, which its noise is made from. What is broken in a frame is
silent.
-}
decodeFrame : Info -> Int -> Bytes -> State -> ( FlatArray Float, State )
decodeFrame fileInfo index frame state =
    let
        elements : List Element
        elements =
            readElements fileInfo index (Bits.bitWords frame) (8 * Bytes.width frame) 0 []

        go :
            List Element
            -> State
            -> List ( Int, FlatArray Float, FlatArray Float )
            -> State
            -> ( List ( Int, FlatArray Float, FlatArray Float ), State )
        go left before done after =
            case left of
                element :: rest ->
                    let
                        ( first, firstAfter ) =
                            synthesize element.first (List.head before |> Maybe.withDefault silentChannel)

                        beforeSecond : State
                        beforeSecond =
                            List.drop 1 before
                    in
                    if element.kind == 1 then
                        let
                            ( second, secondAfter ) =
                                synthesize element.second (List.head beforeSecond |> Maybe.withDefault silentChannel)
                        in
                        go
                            rest
                            (List.drop 1 beforeSecond)
                            (( 1, first, second ) :: done)
                            (secondAfter :: firstAfter :: after)

                    else
                        go rest beforeSecond (( element.kind, first, first ) :: done) (firstAfter :: after)

                [] ->
                    ( List.reverse done, List.reverse after )

        ( parts, stateAfter ) =
            go elements state [] []
    in
    ( mix fileInfo.channels parts, stateAfter )


{-| The parts of a frame as one or two channels. More than two (a film's) become left and right as is
usual: the middle and the ones behind go in at 0.7, and all is made quieter so that nothing gets too loud. The
low tones are left out.
-}
mix : Int -> List ( Int, FlatArray Float, FlatArray Float ) -> FlatArray Float
mix channels parts =
    case List.filter (\( kind, _, _ ) -> kind /= 3) parts of
        [] ->
            FlatArray.repeat (channels * samplesPerFrame) 0

        [ ( _, first, second ) ] ->
            if channels == 1 then
                first

            else
                FlatArray.initialize (2 * samplesPerFrame)
                    (\i ->
                        if Bitwise.and i 1 == 0 then
                            number (Bitwise.shiftRightBy 1 i) first

                        else
                            number (Bitwise.shiftRightBy 1 i) second
                    )

        several ->
            let
                quieter : Float
                quieter =
                    1 / (1 + 2 * sqrt 0.5)

                -- The first pair is the one in front.
                share :
                    ( Int, FlatArray Float, FlatArray Float )
                    -> ( Bool, List ( Float, FlatArray Float, FlatArray Float ) )
                    -> ( Bool, List ( Float, FlatArray Float, FlatArray Float ) )
                share ( kind, first, second ) ( pairSeen, done ) =
                    if kind == 1 && not pairSeen then
                        ( True, ( quieter, first, second ) :: done )

                    else
                        ( pairSeen, ( quieter * sqrt 0.5, first, second ) :: done )

                shares : List ( Float, FlatArray Float, FlatArray Float )
                shares =
                    List.foldl share ( False, [] ) several |> Tuple.second
            in
            FlatArray.initialize (2 * samplesPerFrame)
                (\i ->
                    List.foldl
                        (\( volume, first, second ) sum ->
                            if Bitwise.and i 1 == 0 then
                                sum + volume * number (Bitwise.shiftRightBy 1 i) first

                            else
                                sum + volume * number (Bitwise.shiftRightBy 1 i) second
                        )
                        0
                        shares
                )


readElements : Info -> Int -> FlatArray Int -> Int -> Int -> List Element -> List Element
readElements fileInfo index words total pos done =
    let
        kind : Int
        kind =
            Bits.peek words pos 3

        -- What the noise of the next channel is made from.
        seed : Int
        seed =
            index * 16 + 2 * List.length done
    in
    if pos + 3 > total then
        List.reverse done

    else if kind == 0 || kind == 3 then
        let
            block : Block
            block =
                readBlockInfo fileInfo.rate words (pos + 15)

            ( coded, end ) =
                -- A channel's own block info comes after its gain.
                readChannel words total block (pos + 7) block.end
        in
        if end > total then
            List.reverse done

        else
            readElements fileInfo
                index
                words
                total
                (max (pos + 1) end)
                ({ kind = kind
                 , first = finish fileInfo.rate block coded.tns (scale seed coded)
                 , second = silentSpectrum
                 }
                    :: done
                )

    else if kind == 1 then
        let
            shared : Bool
            shared =
                Bits.peek words (pos + 7) 1 == 1

            sharedBlock : Block
            sharedBlock =
                readBlockInfo fileInfo.rate words (pos + 8)

            -- Which bands are coded as a sum and a difference: none, those listed, or all.
            midSide : Int
            midSide =
                if shared then
                    Bits.peek words sharedBlock.end 2

                else
                    0

            midSideAt : Int
            midSideAt =
                sharedBlock.end + 2

            firstAt : Int
            firstAt =
                if not shared then
                    pos + 8

                else if midSide == 1 then
                    midSideAt + sharedBlock.bandCount * List.length sharedBlock.groups

                else
                    midSideAt

            block : Block
            block =
                if shared then
                    sharedBlock

                else
                    readBlockInfo fileInfo.rate words (firstAt + 8)

            ( first, secondAt ) =
                readChannel words
                    total
                    block
                    firstAt
                    (if shared then
                        firstAt + 8

                     else
                        block.end
                    )

            secondBlock : Block
            secondBlock =
                if shared then
                    sharedBlock

                else
                    readBlockInfo fileInfo.rate words (secondAt + 8)

            ( second, end ) =
                readChannel words
                    total
                    secondBlock
                    secondAt
                    (if shared then
                        secondAt + 8

                     else
                        secondBlock.end
                    )

            isMidSide : Int -> Bool
            isMidSide band =
                midSide == 2 || (midSide == 1 && Bits.peek words (midSideAt + band) 1 == 1)

            firstLines : FlatArray Float
            firstLines =
                scale seed first

            secondLines : FlatArray Float
            secondLines =
                scale (seed + 1) second

            ( left, right ) =
                if shared then
                    stereo isMidSide (midSide == 1) first.bands second.bands firstLines secondLines

                else
                    ( firstLines, secondLines )
        in
        if end > total then
            List.reverse done

        else
            readElements fileInfo
                index
                words
                total
                (max (pos + 1) end)
                ({ kind = 1
                 , first = finish fileInfo.rate block first.tns left
                 , second = finish fileInfo.rate secondBlock second.tns right
                 }
                    :: done
                )

    else if kind == 4 then
        -- Data for something else.
        let
            short : Int
            short =
                Bits.peek words (pos + 8) 8

            ( bytes, start ) =
                if short == 255 then
                    ( 255 + Bits.peek words (pos + 16) 8, pos + 24 )

                else
                    ( short, pos + 16 )
        in
        readElements fileInfo
            index
            words
            total
            (max (pos + 1)
                ((if Bits.peek words (pos + 7) 1 == 1 then
                    8 * ((start + 7) // 8)

                  else
                    start
                 )
                    + 8
                    * bytes
                )
            )
            done

    else if kind == 6 then
        -- Filling, or HE-AAC's high tones.
        let
            short : Int
            short =
                Bits.peek words (pos + 3) 4
        in
        readElements fileInfo
            index
            words
            total
            (max (pos + 1)
                (if short == 15 then
                    pos + 15 + 8 * (14 + Bits.peek words (pos + 7) 8)

                 else
                    pos + 7 + 8 * short
                )
            )
            done

    else
        -- The end, or something this doesn't read.
        List.reverse done



-- A CHANNEL


{-| How a block of 1024 lines is divided.
-}
type alias Block =
    { -- 0 one long block, 1 one before short ones, 2 eight short ones, 3 one after short ones
      sequence : Int
    , shape : Int
    , -- How many bands have any lines
      bandCount : Int
    , -- How many short blocks are in each group: those have their bands' lines together, and the gains
      -- in common. One long block is a group of one.
      groups : List Int
    , -- Where in a block each band starts
      offsets : FlatArray Int
    , end : Int
    }


readBlockInfo : Int -> FlatArray Int -> Int -> Block
readBlockInfo rate words pos =
    let
        sequence : Int
        sequence =
            Bits.peek words (pos + 1) 2

        shape : Int
        shape =
            Bits.peek words (pos + 3) 1

        offsets : FlatArray Int
        offsets =
            bandOffsets sequence rate

        bandsIn : Int
        bandsIn =
            FlatArray.length offsets - 1
    in
    if sequence == 2 then
        let
            -- A bit for each short block but the first: whether it is in the group of the one before.
            together : Int
            together =
                Bits.peek words (pos + 8) 7

            groups : List Int
            groups =
                List.foldl
                    (\i done ->
                        case done of
                            size :: rest ->
                                if Bitwise.and 1 (Bitwise.shiftRightBy i together) == 1 then
                                    (size + 1) :: rest

                                else
                                    1 :: done

                            [] ->
                                [ 1 ]
                    )
                    [ 1 ]
                    [ 6, 5, 4, 3, 2, 1, 0 ]
                    |> List.reverse
        in
        { sequence = 2
        , shape = shape
        , bandCount = min bandsIn (Bits.peek words (pos + 4) 4)
        , groups = groups
        , offsets = offsets
        , end = pos + 15
        }

    else
        { sequence = sequence
        , shape = shape
        , bandCount = min bandsIn (Bits.peek words (pos + 4) 6)
        , groups = [ 1 ]
        , offsets = offsets
        , end = pos + 11
        }


{-| The lines of a band of a group of blocks, those of the first block first.
-}
type alias Band =
    { -- In each of `blocks` blocks
      width : Int
    , blocks : Int
    , -- The table its lines' codes are in, or 0 when they are all 0, or one of the ones below
      code : Int
    , -- What its lines are multiplied by; for noise, how loud it is, and for intensity stereo, how loud the
      -- right channel is next to the left
      gain : Float
    }


{-| Noise, which isn't coded but made here.
-}
noiseCode : Int
noiseCode =
    13


{-| Intensity stereo: the right channel has the left's lines, upside down with this code and as they are with the one after it (15).
-}
oppositeCode : Int
oppositeCode =
    14


type alias Coded =
    { bands : List Band
    , -- The lines of all bands, in their order, before they are scaled
      lines : FlatArray Int
    , tns : List Filter
    }


{-| Reads what a channel has of its own. `gainAt` is where that starts, and `pos` where it goes on after the
block info.
-}
readChannel : FlatArray Int -> Int -> Block -> Int -> Int -> ( Coded, Int )
readChannel words total block gainAt pos =
    let
        globalGain : Int
        globalGain =
            Bits.peek words gainAt 8

        ( codes, codesEnd ) =
            readSections words total block block.groups 0 pos []

        ( bands, bandsEnd ) =
            readGains words
                total
                (List.concatMap (\blocks -> List.map (\width -> ( width, blocks )) (bandWidths block)) block.groups)
                codes
                { pos = codesEnd, gain = globalGain, noise = globalGain - 90, noiseSeen = False, place = 0 }
                []

        ( pulses, pulsesEnd ) =
            if Bits.peek words bandsEnd 1 == 1 then
                readPulses words block (bandsEnd + 1)

            else
                ( [], bandsEnd + 1 )

        ( filters, filtersEnd ) =
            if Bits.peek words pulsesEnd 1 == 1 then
                readFilters words
                    block
                    (if block.sequence == 2 then
                        8

                     else
                        1
                    )
                    0
                    (pulsesEnd + 1)
                    []

            else
                ( [], pulsesEnd + 1 )

        -- A bit for something AAC-LC doesn't have.
        ( lines, end ) =
            readLines words total bands (filtersEnd + 1) []
    in
    if codesEnd > total || bandsEnd > total || filtersEnd > total then
        ( { bands = [], lines = FlatArray.empty, tns = [] }, total + 1 )

    else
        ( { bands = bands, lines = addPulses pulses (FlatArray.fromList (List.reverse lines)), tns = filters }, end )


bandWidths : Block -> List Int
bandWidths block =
    List.range 0 (block.bandCount - 1) |> List.map (\band -> at (band + 1) block.offsets - at band block.offsets)


{-| The table each band's codes are in: bands next to each other that have the same are said together.
-}
readSections : FlatArray Int -> Int -> Block -> List Int -> Int -> Int -> List Int -> ( List Int, Int )
readSections words total block groups band pos done =
    let
        lengthBits : Int
        lengthBits =
            if block.sequence == 2 then
                3

            else
                5

        readLength : Int -> Int -> ( Int, Int )
        readLength sofar lengthAt =
            let
                more : Int
                more =
                    Bits.peek words lengthAt lengthBits
            in
            if more == 2 ^ lengthBits - 1 && lengthAt < total then
                readLength (sofar + more) (lengthAt + lengthBits)

            else
                ( sofar + more, lengthAt + lengthBits )
    in
    case groups of
        _ :: rest ->
            if pos > total then
                ( [], pos )

            else if band >= block.bandCount then
                readSections words total block rest 0 pos done

            else
                let
                    ( length, end ) =
                        readLength 0 (pos + 4)

                    count : Int
                    count =
                        min length (block.bandCount - band)
                in
                readSections
                    words
                    total
                    block
                    groups
                    (band + count)
                    (max (pos + 1) end)
                    (List.repeat count (Bits.peek words pos 4) ++ done)

        [] ->
            ( List.reverse done, pos )


type alias Gains =
    { pos : Int, gain : Int, noise : Int, noiseSeen : Bool, place : Int }


{-| Each band's gain is coded as how much it differs from the last one of its kind.
-}
readGains : FlatArray Int -> Int -> List ( Int, Int ) -> List Int -> Gains -> List Band -> ( List Band, Int )
readGains words total sizes codes state done =
    case sizes of
        ( width, blocks ) :: otherSizes ->
            case codes of
                code :: otherCodes ->
                    let
                        entry : Int
                        entry =
                            Bits.lookUp words gainCodes state.pos

                        change : Int
                        change =
                            Bitwise.shiftRightBy 5 entry - 60

                        after : Int
                        after =
                            state.pos + Bitwise.and 31 entry

                        go : Gains -> Float -> ( List Band, Int )
                        go next gain =
                            readGains
                                words
                                total
                                otherSizes
                                otherCodes
                                next
                                ({ width = width, blocks = blocks, code = code, gain = gain } :: done)
                    in
                    if state.pos > total then
                        ( [], state.pos )

                    else if code == 0 then
                        go state 0

                    else if code == noiseCode then
                        if state.noiseSeen then
                            go
                                { state | pos = after, noise = state.noise + change }
                                (2 ^ (toFloat (state.noise + change) / 4))

                        else
                            let
                                noise : Int
                                noise =
                                    state.noise + Bits.peek words state.pos 9 - 256
                            in
                            go
                                { state | pos = state.pos + 9, noise = noise, noiseSeen = True }
                                (2 ^ (toFloat noise / 4))

                    else if code >= oppositeCode then
                        go
                            { state | pos = after, place = state.place + change }
                            (2 ^ (toFloat -(state.place + change) / 4))

                    else
                        go
                            { state | pos = after, gain = state.gain + change }
                            (2 ^ (toFloat (state.gain + change - 100) / 4))

                [] ->
                    ( List.reverse done, state.pos )

        [] ->
            ( List.reverse done, state.pos )



-- LINES


{-| The lines of all bands, added to the front of the list.
-}
readLines : FlatArray Int -> Int -> List Band -> Int -> List Int -> ( List Int, Int )
readLines words total bands pos done =
    case bands of
        band :: rest ->
            let
                count : Int
                count =
                    band.width * band.blocks
            in
            if pos > total then
                ( [], pos )

            else if band.code == 0 || band.code > 11 then
                readLines words total rest pos (addZeros count done)

            else
                let
                    table : Bits.CodeTable
                    table =
                        Array.get (band.code - 1) lineCodes |> Maybe.withDefault Bits.noCodes

                    ( lines, end ) =
                        if band.code <= 4 then
                            readFours words table (band.code <= 2) count pos done

                        else
                            readPairs words
                                table
                                (if band.code <= 6 then
                                    4

                                 else
                                    0
                                )
                                count
                                pos
                                done
                in
                readLines words total rest end lines

        [] ->
            ( done, pos )


addZeros : Int -> List Int -> List Int
addZeros count done =
    if count <= 0 then
        done

    else
        addZeros (count - 1) (0 :: done)


{-| Four lines to a code, each from -1 to 1 (`signed`), or from 0 to 2 and a bit after the code for the sign
of each that isn't 0.
-}
readFours : FlatArray Int -> Bits.CodeTable -> Bool -> Int -> Int -> List Int -> ( List Int, Int )
readFours words table signed count pos done =
    if count <= 0 then
        ( done, pos )

    else
        let
            entry : Int
            entry =
                Bits.lookUp words table pos

            value : Int
            value =
                Bitwise.shiftRightBy 5 entry

            after : Int
            after =
                pos + Bitwise.and 31 entry

            first : Int
            first =
                value // 27

            second : Int
            second =
                modBy 3 (value // 9)

            third : Int
            third =
                modBy 3 (value // 3)

            fourth : Int
            fourth =
                modBy 3 value
        in
        if signed then
            readFours
                words
                table
                signed
                (count - 4)
                after
                ((fourth - 1) :: (third - 1) :: (second - 1) :: (first - 1) :: done)

        else
            let
                secondAt : Int
                secondAt =
                    signEnd first after

                thirdAt : Int
                thirdAt =
                    signEnd second secondAt

                fourthAt : Int
                fourthAt =
                    signEnd third thirdAt
            in
            readFours words
                table
                signed
                (count - 4)
                (signEnd fourth fourthAt)
                (withSign words fourth fourthAt
                    :: withSign words third thirdAt
                    :: withSign words second secondAt
                    :: withSign words first after
                    :: done
                )


signEnd : Int -> Int -> Int
signEnd value pos =
    if value == 0 then
        pos

    else
        pos + 1


withSign : FlatArray Int -> Int -> Int -> Int
withSign words value pos =
    if value /= 0 && Bits.peek words pos 1 == 1 then
        -value

    else
        value


{-| Two lines to a code, from -`middle` to `middle`, or when that is 0, with signs as in `readFours`. A 16 (only the
last table has any) stands for a bigger number, which comes after the signs.
-}
readPairs : FlatArray Int -> Bits.CodeTable -> Int -> Int -> Int -> List Int -> ( List Int, Int )
readPairs words table middle count pos done =
    if count <= 0 then
        ( done, pos )

    else
        let
            entry : Int
            entry =
                Bits.lookUp words table pos

            after : Int
            after =
                pos + Bitwise.and 31 entry

            first : Int
            first =
                Bitwise.shiftRightBy 10 entry

            second : Int
            second =
                Bitwise.and 31 (Bitwise.shiftRightBy 5 entry)
        in
        if middle > 0 then
            readPairs words table middle (count - 2) after ((second - middle) :: (first - middle) :: done)

        else
            let
                secondAt : Int
                secondAt =
                    signEnd first after

                end : Int
                end =
                    signEnd second secondAt
            in
            if first < 16 && second < 16 then
                readPairs
                    words
                    table
                    middle
                    (count - 2)
                    end
                    (withSign words second secondAt :: withSign words first after :: done)

            else
                let
                    ( bigFirst, firstEnd ) =
                        readBig words first end

                    ( bigSecond, secondEnd ) =
                        readBig words second firstEnd
                in
                readPairs
                    words
                    table
                    middle
                    (count - 2)
                    secondEnd
                    (withSign words bigSecond secondAt :: withSign words bigFirst after :: done)


{-| A number from 16 on: as many 1s as it has bits more than 5, a 0, and its bits after the first.
-}
readBig : FlatArray Int -> Int -> Int -> ( Int, Int )
readBig words value pos =
    let
        bits : Int -> Int
        bits count =
            if count < 13 && Bits.peek words (pos + count - 4) 1 == 1 then
                bits (count + 1)

            else
                count

        size : Int
        size =
            bits 4
    in
    if value < 16 then
        ( value, pos )

    else
        ( Bitwise.shiftLeftBy size 1 + Bits.peek words (pos + size - 3) size, pos + size - 3 + size )


{-| A few lines that stick out can be coded apart: where they are, and how much bigger they are.
-}
readPulses : FlatArray Int -> Block -> Int -> ( List ( Int, Int ), Int )
readPulses words block pos =
    let
        count : Int
        count =
            Bits.peek words pos 2 + 1

        start : Int
        start =
            at (Bits.peek words (pos + 2) 6) block.offsets

        pulse : Int -> ( Int, List ( Int, Int ) ) -> ( Int, List ( Int, Int ) )
        pulse i ( line, done ) =
            let
                next : Int
                next =
                    line + Bits.peek words (pos + 8 + 9 * i) 5
            in
            ( next, ( next, Bits.peek words (pos + 13 + 9 * i) 4 ) :: done )
    in
    ( List.foldl pulse ( start, [] ) (List.range 0 (count - 1)) |> Tuple.second, pos + 8 + 9 * count )


addPulses : List ( Int, Int ) -> FlatArray Int -> FlatArray Int
addPulses pulses lines =
    if List.isEmpty pulses then
        lines

    else
        FlatArray.indexedMap
            (\i line ->
                List.foldl
                    (\( place, size ) value ->
                        if place /= i then
                            value

                        else if value > 0 then
                            value + size

                        else
                            value - size
                    )
                    line
                    pulses
            )
            lines


{-| The lines in their real size.
-}
scale : Int -> Coded -> FlatArray Float
scale seed coded =
    scaleBands coded.lines coded.bands 0 (modBy 4294967296 ((seed + 1) * 1000003)) []
        |> List.reverse
        |> FlatArray.fromList


scaleBands : FlatArray Int -> List Band -> Int -> Int -> List Float -> List Float
scaleBands lines bands start random done =
    case bands of
        band :: rest ->
            let
                end : Int
                end =
                    start + band.width * band.blocks
            in
            if band.code == noiseCode then
                let
                    ( noisy, after ) =
                        addNoise band band.blocks random done
                in
                scaleBands lines rest end after noisy

            else
                scaleBands lines rest end random (scaleLines lines band.gain start end done)

        [] ->
            done


scaleLines : FlatArray Int -> Float -> Int -> Int -> List Float -> List Float
scaleLines lines gain i end done =
    if i >= end then
        done

    else
        scaleLines lines gain (i + 1) end (realSize (at i lines) * gain :: done)


realSize : Int -> Float
realSize line =
    let
        size : Int
        size =
            abs line

        power : Float
        power =
            if size < 64 then
                number size powers

            else
                toFloat size ^ (4 / 3)
    in
    if line < 0 then
        -power

    else
        power


{-| The numbers up to 63 to the power of 4/3.
-}
powers : FlatArray Float
powers =
    FlatArray.initialize 64 (\i -> toFloat i ^ (4 / 3))


{-| Noise for each block of a band, as loud as its gain says.
-}
addNoise : Band -> Int -> Int -> List Float -> ( List Float, Int )
addNoise band blocks random done =
    if blocks <= 0 then
        ( done, random )

    else
        let
            make : Int -> Int -> Float -> List Float -> { lines : List Float, loudness : Float, random : Int }
            make left before loudness lines =
                if left <= 0 then
                    { lines = lines, loudness = loudness, random = before }

                else
                    let
                        next : Int
                        next =
                            modBy 4294967296 (before * 1664525 + 1013904223)

                        line : Float
                        line =
                            toFloat (next - 2147483648) / 2147483648
                    in
                    make (left - 1) next (loudness + line * line) (line :: lines)

            made : { lines : List Float, loudness : Float, random : Int }
            made =
                make band.width random 0 []

            gain : Float
            gain =
                band.gain / sqrt (max 1.0e-9 made.loudness)
        in
        addNoise band (blocks - 1) made.random (List.foldl (\line lines -> line * gain :: lines) done made.lines)


{-| The left and right lines from what is coded: them, or in some bands their sum and difference ("mid" and
"side"), or only the left's and how loud the right's are next to them.
-}
stereo :
    (Int -> Bool)
    -> Bool
    -> List Band
    -> List Band
    -> FlatArray Float
    -> FlatArray Float
    -> ( FlatArray Float, FlatArray Float )
stereo isMidSide isListed firstBands secondBands first second =
    let
        go : Int -> Int -> List Band -> List Band -> List Float -> List Float -> ( FlatArray Float, FlatArray Float )
        go index start firsts seconds lefts rights =
            case firsts of
                firstBand :: otherFirsts ->
                    case seconds of
                        secondBand :: otherSeconds ->
                            let
                                end : Int
                                end =
                                    start + firstBand.width * firstBand.blocks

                                next : ( List Float, List Float ) -> ( FlatArray Float, FlatArray Float )
                                next ( newLefts, newRights ) =
                                    go (index + 1) end otherFirsts otherSeconds newLefts newRights
                            in
                            if secondBand.code >= oppositeCode then
                                let
                                    -- A band that is also marked as a sum and a difference is the other way up.
                                    isOpposite : Bool
                                    isOpposite =
                                        (secondBand.code == oppositeCode) /= (isListed && isMidSide index)
                                in
                                next
                                    (addShared first
                                        (if isOpposite then
                                            -secondBand.gain

                                         else
                                            secondBand.gain
                                        )
                                        start
                                        end
                                        lefts
                                        rights
                                    )

                            else if isMidSide index && firstBand.code /= noiseCode then
                                next (addMidSide first second start end lefts rights)

                            else if isMidSide index && secondBand.code == noiseCode then
                                -- The same noise on both sides.
                                next
                                    (addShared
                                        first
                                        (secondBand.gain / max 1.0e-30 firstBand.gain)
                                        start
                                        end
                                        lefts
                                        rights
                                    )

                            else
                                next ( addLines first start end lefts, addLines second start end rights )

                        [] ->
                            ( finishList lefts, finishList rights )

                [] ->
                    ( finishList lefts, finishList rights )

        finishList : List Float -> FlatArray Float
        finishList lines =
            FlatArray.fromList (List.reverse lines)
    in
    go 0 0 firstBands secondBands [] []


addLines : FlatArray Float -> Int -> Int -> List Float -> List Float
addLines lines i end done =
    if i >= end then
        done

    else
        addLines lines (i + 1) end (number i lines :: done)


addMidSide : FlatArray Float -> FlatArray Float -> Int -> Int -> List Float -> List Float -> ( List Float, List Float )
addMidSide mid side i end lefts rights =
    if i >= end then
        ( lefts, rights )

    else
        addMidSide mid side (i + 1) end (number i mid + number i side :: lefts) (number i mid - number i side :: rights)


addShared : FlatArray Float -> Float -> Int -> Int -> List Float -> List Float -> ( List Float, List Float )
addShared lines gain i end lefts rights =
    if i >= end then
        ( lefts, rights )

    else
        addShared lines gain (i + 1) end (number i lines :: lefts) (number i lines * gain :: rights)


{-| The lines of a channel, ready for `synthesize`: up to 1024 of one long block, or 128 of each of the eight
short ones. The ones that aren't there are 0.
-}
type alias Spectrum =
    { sequence : Int, shape : Int, lines : FlatArray Float }


silentSpectrum : Spectrum
silentSpectrum =
    { sequence = 0, shape = 0, lines = FlatArray.empty }


finish : Int -> Block -> List Filter -> FlatArray Float -> Spectrum
finish rate block filters lines =
    { sequence = block.sequence
    , shape = block.shape
    , lines =
        List.foldl (applyFilter rate block)
            (if block.sequence == 2 then
                byBlock block lines

             else
                lines
            )
            filters
    }


{-| The lines of short blocks, which are coded a group's band at a time, a block at a time.
-}
byBlock : Block -> FlatArray Float -> FlatArray Float
byBlock block lines =
    let
        lineCount : Int
        lineCount =
            at block.bandCount block.offsets

        -- For each short block: where its group starts, how many are in it, and which of them it is.
        places : FlatArray ( Int, Int, Int )
        places =
            List.foldl
                (\size ( start, done ) ->
                    ( start + size * lineCount
                    , List.foldl (\i acc -> ( start, size, i ) :: acc) done (List.range 0 (size - 1))
                    )
                )
                ( 0, [] )
                block.groups
                |> Tuple.second
                |> List.reverse
                |> FlatArray.fromList

        -- For each line of a block: where its band starts, and how wide it is.
        bands : FlatArray ( Int, Int )
        bands =
            List.foldl
                (\width ( start, done ) -> ( start + width, List.repeat width ( start, width ) ++ done ))
                ( 0, [] )
                (bandWidths block)
                |> Tuple.second
                |> List.reverse
                |> FlatArray.fromList
    in
    FlatArray.initialize 1024
        (\index ->
            let
                line : Int
                line =
                    Bitwise.and 127 index
            in
            case FlatArray.get line bands of
                Just ( bandStart, width ) ->
                    case FlatArray.get (Bitwise.shiftRightBy 7 index) places of
                        Just ( groupStart, size, i ) ->
                            number (groupStart + bandStart * size + i * width + (line - bandStart)) lines

                        Nothing ->
                            0

                Nothing ->
                    0
        )



-- SHAPING NOISE IN TIME


{-| A filter over some of the bands of a block, which undoes one that the encoder put them through (AAC's
"temporal noise shaping").
-}
type alias Filter =
    { block : Int
    , -- The bands, up to before `to`
      from : Int
    , to : Int
    , downwards : Bool
    , factors : List Float
    }


{-| The filters of this block and the ones after it.
-}
readFilters : FlatArray Int -> Block -> Int -> Int -> Int -> List Filter -> ( List Filter, Int )
readFilters words block blockCount index pos done =
    let
        isShort : Bool
        isShort =
            block.sequence == 2

        bits : Int -> Int -> Int
        bits long short =
            if isShort then
                short

            else
                long

        count : Int
        count =
            Bits.peek words pos (bits 2 1)

        precision : Int
        precision =
            3 + Bits.peek words (pos + bits 2 1) 1

        filters : Int -> Int -> Int -> List Filter -> ( List Filter, Int )
        filters left to filterAt sofar =
            if left <= 0 then
                ( sofar, filterAt )

            else
                let
                    from : Int
                    from =
                        max 0 (to - Bits.peek words filterAt (bits 6 4))

                    order : Int
                    order =
                        Bits.peek words (filterAt + bits 6 4) (bits 5 3)

                    flagsAt : Int
                    flagsAt =
                        filterAt + bits 11 7

                    factorBits : Int
                    factorBits =
                        precision - Bits.peek words (flagsAt + 1) 1
                in
                if order == 0 then
                    filters (left - 1) from flagsAt sofar

                else
                    filters (left - 1)
                        from
                        (flagsAt + 2 + order * factorBits)
                        ({ block = index
                         , from = from
                         , to = to
                         , downwards = Bits.peek words flagsAt 1 == 1
                         , factors =
                            List.range 0 (min 20 order - 1)
                                |> List.map
                                    (\i ->
                                        reflection
                                            precision
                                            factorBits
                                            (Bits.peek words (flagsAt + 2 + i * factorBits) factorBits)
                                    )
                                |> filterFactors
                         }
                            :: sofar
                        )
    in
    if index >= blockCount then
        ( List.reverse done, pos )

    else if count == 0 then
        readFilters words block blockCount (index + 1) (pos + bits 2 1) done

    else
        let
            ( sofar, end ) =
                filters count (FlatArray.length block.offsets - 1) (pos + bits 2 1 + 1) done
        in
        readFilters words block blockCount (index + 1) end sofar


{-| A number of `bits` bits, the first of them its sign, that stands for a sine.
-}
reflection : Int -> Int -> Int -> Float
reflection precision bits coded =
    let
        value : Int
        value =
            if coded >= 2 ^ (bits - 1) then
                coded - 2 ^ bits

            else
                coded

        half : Float
        half =
            if value >= 0 then
                -0.5

            else
                0.5
    in
    sin (toFloat value * pi / 2 / (toFloat (2 ^ (precision - 1)) + half))


{-| What each of the lines before a line is multiplied by, the nearest first.
-}
filterFactors : List Float -> List Float
filterFactors reflections =
    List.foldl
        (\k factors -> List.map2 (\a b -> a + k * b) factors (List.reverse factors) ++ [ k ])
        []
        reflections


{-| Only bands up to this one are filtered, by the sample rate's number.
-}
filteredBands : { long : FlatArray Int, short : FlatArray Int }
filteredBands =
    { long = FlatArray.fromList [ 31, 31, 34, 40, 42, 51, 46, 46, 42, 42, 42, 39 ]
    , short = FlatArray.fromList [ 9, 9, 10, 14, 14, 14, 14, 14, 14, 14, 14, 14 ]
    }


applyFilter : Int -> Block -> Filter -> FlatArray Float -> FlatArray Float
applyFilter rate block filter lines =
    let
        lineAt : Int -> Int
        lineAt band =
            128
                * filter.block
                + at
                    (min band
                        (min block.bandCount
                            (at rate
                                (if block.sequence == 2 then
                                    filteredBands.short

                                 else
                                    filteredBands.long
                                )
                            )
                        )
                    )
                    block.offsets

        start : Int
        start =
            lineAt filter.from

        end : Int
        end =
            lineAt filter.to

        filtered : FlatArray Float
        filtered =
            if filter.downwards then
                FlatArray.fromList (filterLines filter.factors lines (end - 1) -1 (end - start) [])

            else
                FlatArray.fromList (List.reverse (filterLines filter.factors lines start 1 (end - start) []))
    in
    if end <= start then
        lines

    else
        FlatArray.append
            (FlatArray.slice 0 start lines)
            (FlatArray.append filtered (FlatArray.slice end (FlatArray.length lines) lines))


{-| The filtered lines, the last one first.
-}
filterLines : List Float -> FlatArray Float -> Int -> Int -> Int -> List Float -> List Float
filterLines factors lines i step count done =
    if count <= 0 then
        done

    else
        filterLines factors lines (i + step) step (count - 1) (without factors done (number i lines) :: done)


without : List Float -> List Float -> Float -> Float
without factors before line =
    case factors of
        factor :: otherFactors ->
            case before of
                last :: others ->
                    without otherFactors others (line - factor * last)

                [] ->
                    line

        [] ->
            line



-- LINES TO SAMPLES


{-| The 1024 samples of a frame. Each block gives twice as many samples as it has lines, which fade in
over the end of the block before it and out under the start of the next.
-}
synthesize : Spectrum -> Channel -> ( FlatArray Float, Channel )
synthesize spectrum channel =
    let
        isShort : Bool
        isShort =
            spectrum.sequence == 2

        waves : FlatArray Float
        waves =
            if isShort then
                List.foldl
                    (\block done ->
                        FlatArray.append done (CosineTransform.cosines shortTransform (128 * block) spectrum.lines)
                    )
                    FlatArray.empty
                    (List.range 0 7)

            else
                CosineTransform.cosines longTransform 0 spectrum.lines

        longIn : FlatArray Float
        longIn =
            if channel.shape == 1 then
                longKaiser

            else
                longSine

        shortIn : FlatArray Float
        shortIn =
            if channel.shape == 1 then
                shortKaiser

            else
                shortSine

        longOut : FlatArray Float
        longOut =
            if spectrum.shape == 1 then
                longKaiser

            else
                longSine

        shortOut : FlatArray Float
        shortOut =
            if spectrum.shape == 1 then
                shortKaiser

            else
                shortSine

        -- The first and the second half of a long block's samples.
        rising : Int -> Float
        rising i =
            if i < 512 then
                number (i + 512) waves

            else
                -(number (1535 - i) waves)

        falling : Int -> Float
        falling i =
            if i < 512 then
                -(number (511 - i) waves)

            else
                -(number (i - 512) waves)

        -- Sample `i` of the eight short blocks, which start 128 samples after each other.
        shorts : Int -> Float
        shorts i =
            if i < 0 || i >= 1152 then
                0

            else
                let
                    block : Int
                    block =
                        Bitwise.shiftRightBy 7 i

                    j : Int
                    j =
                        Bitwise.and 127 i

                    start : Int
                    start =
                        128 * block

                    before : Int
                    before =
                        start - 128
                in
                (if block == 8 then
                    0

                 else
                    number j
                        (if block == 0 then
                            shortIn

                         else
                            shortOut
                        )
                        * (if j < 64 then
                            number (start + j + 64) waves

                           else
                            -(number (start + 191 - j) waves)
                          )
                )
                    + (if block == 0 then
                        0

                       else
                        number (127 - j) shortOut
                            * (if j < 64 then
                                -(number (before + 63 - j) waves)

                               else
                                -(number (before + j - 64) waves)
                              )
                      )

        firstHalf : Int -> Float
        firstHalf i =
            case spectrum.sequence of
                2 ->
                    shorts (i - 448)

                3 ->
                    if i < 448 then
                        0

                    else if i < 576 then
                        rising i * number (i - 448) shortIn

                    else
                        rising i

                _ ->
                    rising i * number i longIn

        secondHalf : Int -> Float
        secondHalf i =
            case spectrum.sequence of
                2 ->
                    shorts (i + 576)

                1 ->
                    if i < 448 then
                        falling i

                    else if i < 576 then
                        falling i * number (575 - i) shortOut

                    else
                        0

                _ ->
                    falling i * number (1023 - i) longOut
    in
    if FlatArray.isEmpty spectrum.lines then
        ( FlatArray.initialize 1024 (\i -> number i channel.overlap)
        , { overlap = FlatArray.empty, shape = spectrum.shape }
        )

    else
        ( FlatArray.initialize 1024 (\i -> number i channel.overlap + firstHalf i)
        , { overlap = FlatArray.initialize 1024 secondHalf, shape = spectrum.shape }
        )


{-| Samples are 16-bit numbers in the standard, hence the 32768.
-}
longTransform : CosineTransform.Transform
longTransform =
    CosineTransform.transform { size = 1024, volume = 1 / (1024 * 32768) }


shortTransform : CosineTransform.Transform
shortTransform =
    CosineTransform.transform { size = 128, volume = 1 / (128 * 32768) }



-- WINDOWS


{-| How blocks fade in; they fade out the other way round.
-}
longSine : FlatArray Float
longSine =
    sineWindow 1024


shortSine : FlatArray Float
shortSine =
    sineWindow 128


longKaiser : FlatArray Float
longKaiser =
    kaiserWindow 1024 4


shortKaiser : FlatArray Float
shortKaiser =
    kaiserWindow 128 6


sineWindow : Int -> FlatArray Float
sineWindow size =
    FlatArray.initialize size (\i -> sin (pi * (toFloat i + 0.5) / toFloat (2 * size)))


{-| The Kaiser-Bessel derived window.
-}
kaiserWindow : Int -> Float -> FlatArray Float
kaiserWindow size alpha =
    let
        kaiser : Int -> Float
        kaiser i =
            let
                x : Float
                x =
                    4 * toFloat i / toFloat (2 * size) - 1
            in
            bessel (pi * alpha * sqrt (max 0 (1 - x * x)))

        ( total, sums ) =
            List.foldl (\i ( sum, done ) -> ( sum + kaiser i, (sum + kaiser i) :: done )) ( 0, [] ) (List.range 0 size)
    in
    List.drop 1 sums |> List.reverse |> List.map (\sum -> sqrt (sum / total)) |> FlatArray.fromList


{-| The modified Bessel function of the first kind, of order 0.
-}
bessel : Float -> Float
bessel x =
    let
        go : Float -> Float -> Float -> Float
        go n term sum =
            if n > 1000 || term < sum * 1.0e-17 then
                sum

            else
                let
                    next : Float
                    next =
                        term * (x / (2 * n)) ^ 2
                in
                go (n + 1) next (sum + next)
    in
    go 1 1 1



-- TABLES


{-| Where each band starts in a long or a short block, and where the last one ends, by the sample rate's
number.
-}
bandOffsets : Int -> Int -> FlatArray Int
bandOffsets sequence rate =
    Array.get rate
        (if sequence == 2 then
            shortOffsets

         else
            longOffsets
        )
        |> Maybe.withDefault FlatArray.empty


longOffsets : Array (FlatArray Int)
longOffsets =
    let
        fromEightyEight : FlatArray Int
        fromEightyEight =
            FlatArray.fromList
                [ 0
                , 4
                , 8
                , 12
                , 16
                , 20
                , 24
                , 28
                , 32
                , 36
                , 40
                , 44
                , 48
                , 52
                , 56
                , 64
                , 72
                , 80
                , 88
                , 96
                , 108
                , 120
                , 132
                , 144
                , 156
                , 172
                , 188
                , 212
                , 240
                , 276
                , 320
                , 384
                , 448
                , 512
                , 576
                , 640
                , 704
                , 768
                , 832
                , 896
                , 960
                , 1024
                ]

        forSixtyFour : FlatArray Int
        forSixtyFour =
            FlatArray.fromList
                [ 0
                , 4
                , 8
                , 12
                , 16
                , 20
                , 24
                , 28
                , 32
                , 36
                , 40
                , 44
                , 48
                , 52
                , 56
                , 64
                , 72
                , 80
                , 88
                , 100
                , 112
                , 124
                , 140
                , 156
                , 172
                , 192
                , 216
                , 240
                , 268
                , 304
                , 344
                , 384
                , 424
                , 464
                , 504
                , 544
                , 584
                , 624
                , 664
                , 704
                , 744
                , 784
                , 824
                , 864
                , 904
                , 944
                , 984
                , 1024
                ]

        fromFortyFour : FlatArray Int
        fromFortyFour =
            FlatArray.fromList
                [ 0
                , 4
                , 8
                , 12
                , 16
                , 20
                , 24
                , 28
                , 32
                , 36
                , 40
                , 48
                , 56
                , 64
                , 72
                , 80
                , 88
                , 96
                , 108
                , 120
                , 132
                , 144
                , 160
                , 176
                , 196
                , 216
                , 240
                , 264
                , 292
                , 320
                , 352
                , 384
                , 416
                , 448
                , 480
                , 512
                , 544
                , 576
                , 608
                , 640
                , 672
                , 704
                , 736
                , 768
                , 800
                , 832
                , 864
                , 896
                , 928
                , 1024
                ]

        forThirtyTwo : FlatArray Int
        forThirtyTwo =
            FlatArray.fromList
                [ 0
                , 4
                , 8
                , 12
                , 16
                , 20
                , 24
                , 28
                , 32
                , 36
                , 40
                , 48
                , 56
                , 64
                , 72
                , 80
                , 88
                , 96
                , 108
                , 120
                , 132
                , 144
                , 160
                , 176
                , 196
                , 216
                , 240
                , 264
                , 292
                , 320
                , 352
                , 384
                , 416
                , 448
                , 480
                , 512
                , 544
                , 576
                , 608
                , 640
                , 672
                , 704
                , 736
                , 768
                , 800
                , 832
                , 864
                , 896
                , 928
                , 960
                , 992
                , 1024
                ]

        fromTwentyTwo : FlatArray Int
        fromTwentyTwo =
            FlatArray.fromList
                [ 0
                , 4
                , 8
                , 12
                , 16
                , 20
                , 24
                , 28
                , 32
                , 36
                , 40
                , 44
                , 52
                , 60
                , 68
                , 76
                , 84
                , 92
                , 100
                , 108
                , 116
                , 124
                , 136
                , 148
                , 160
                , 172
                , 188
                , 204
                , 220
                , 240
                , 260
                , 284
                , 308
                , 336
                , 364
                , 396
                , 432
                , 468
                , 508
                , 552
                , 600
                , 652
                , 704
                , 768
                , 832
                , 896
                , 960
                , 1024
                ]

        fromEleven : FlatArray Int
        fromEleven =
            FlatArray.fromList
                [ 0
                , 8
                , 16
                , 24
                , 32
                , 40
                , 48
                , 56
                , 64
                , 72
                , 80
                , 88
                , 100
                , 112
                , 124
                , 136
                , 148
                , 160
                , 172
                , 184
                , 196
                , 212
                , 228
                , 244
                , 260
                , 280
                , 300
                , 320
                , 344
                , 368
                , 396
                , 424
                , 456
                , 492
                , 532
                , 572
                , 616
                , 664
                , 716
                , 772
                , 832
                , 896
                , 960
                , 1024
                ]

        forEight : FlatArray Int
        forEight =
            FlatArray.fromList
                [ 0
                , 12
                , 24
                , 36
                , 48
                , 60
                , 72
                , 84
                , 96
                , 108
                , 120
                , 132
                , 144
                , 156
                , 172
                , 188
                , 204
                , 220
                , 236
                , 252
                , 268
                , 288
                , 308
                , 328
                , 348
                , 372
                , 396
                , 420
                , 448
                , 476
                , 508
                , 544
                , 580
                , 620
                , 664
                , 712
                , 764
                , 820
                , 880
                , 944
                , 1024
                ]
    in
    Array.fromList
        [ fromEightyEight
        , fromEightyEight
        , forSixtyFour
        , fromFortyFour
        , fromFortyFour
        , forThirtyTwo
        , fromTwentyTwo
        , fromTwentyTwo
        , fromEleven
        , fromEleven
        , fromEleven
        , forEight
        ]


shortOffsets : Array (FlatArray Int)
shortOffsets =
    let
        fromEightyEight : FlatArray Int
        fromEightyEight =
            FlatArray.fromList [ 0, 4, 8, 12, 16, 20, 24, 32, 40, 48, 64, 92, 128 ]

        fromFortyFour : FlatArray Int
        fromFortyFour =
            FlatArray.fromList [ 0, 4, 8, 12, 16, 20, 28, 36, 44, 56, 68, 80, 96, 112, 128 ]

        fromTwentyTwo : FlatArray Int
        fromTwentyTwo =
            FlatArray.fromList [ 0, 4, 8, 12, 16, 20, 24, 28, 36, 44, 52, 64, 76, 92, 108, 128 ]

        fromEleven : FlatArray Int
        fromEleven =
            FlatArray.fromList [ 0, 4, 8, 12, 16, 20, 24, 28, 32, 40, 48, 60, 72, 88, 108, 128 ]

        forEight : FlatArray Int
        forEight =
            FlatArray.fromList [ 0, 4, 8, 12, 16, 20, 24, 28, 36, 44, 52, 60, 72, 88, 108, 128 ]
    in
    Array.fromList
        [ fromEightyEight
        , fromEightyEight
        , fromEightyEight
        , fromFortyFour
        , fromFortyFour
        , fromFortyFour
        , fromTwentyTwo
        , fromTwentyTwo
        , fromEleven
        , fromEleven
        , fromEleven
        , forEight
        ]


{-| The codes of the differences between gains, each 60 more than it is (`Bits.makeTable` says how they
are written).
-}
gainCodes : Bits.CodeTable
gainCodes =
    Bits.makeTable
        ("11s31r41t41q41u51p51v61o62061n62172271m72381l82481k82581j92691i91h927a28a1ga29a1fa2aa1eb2cb2bb2d"
            ++ "b2eb1db1bc1cc2fc1ac19c2gc18d2hd17d2id16d2je15e13e2le11e14e12e2ke10f2nf2pf0uf0vg2mg0tg0qg0rg0sg0o"
            ++ "g2oh0ph0mh0ni2qi0li0ji03i01i02i00j32j33j34j35j36j3lj31j2rj2sj2tj2uj2vj30j38j3fj3gj3hj3ij3jj3kj3e"
            ++ "j39j3aj3bj3cj3dj3mj06j08j09j0aj05j37j3oj3nj04j07j0fj0gj0ij0kj0hj0bj0cj0ej0d"
        )


{-| The standard's tables of codes for lines (its table 4.A.2 to 4.A.12): the first four for four lines
each, whose values are the digits of a number in base 3, and the others for two.
-}
lineCodes : Array Bits.CodeTable
lineCodes =
    [ "11852350d51751h51951551b50v71q70m71671e71271a72c71470470s72071g70g71c72671071k71i70a72470c72270e"
        ++ "70u92990j91t91j91f91391191n92191d90p90f90790t91r91p90l90190r91l92592d90n92fa05a09a2ba1va0ba03a0h"
        ++ "a27b1sb0kb0ob1ob2gb08b28b06b00b2ab1ub0qb0ib02b1mb2e"
    , "31842350d51951551750v51b51h61260m61e61a61g61660c61q62060461462662461060g61i60s60e60u60a62c61k61c"
        ++ "62271f72170j71171t72b72770p70t72f70f70170b71n72981r80l80780h80580380r82581v81d81l80n80981j81p813"
        ++ "82d81s80k91o90090o90q92g90691u90i90892891m90292a92e"
    , "10040r40140940351450460c60a60u60d60s61771870v71581m80280581v81g90790g91d90e92290690l90f90i90b91p"
        ++ "91h90m91a91ba1ea11a12a0ja23a19a20a10a08a0ha2ba1ja0ta1na0pb28b1kb16b1qb1cb2cb0ob0nc13c29c25c2ec0q"
        ++ "c2fc26c1ic1ld0kd1sd1fe1te24e21f2gf2df27f1rf1og2ag1u"
    , "41840d41541740v40r41440040440u50s50c50150a50350972371b71h71972272071g71q70g80e81a80m81081e816812"
        ++ "81v81p81d81n80b80l80580f80j80t80781181m80290i90691k92c92691c91i924a1ja2ba25a0pa0ha29a0na1ta13a2f"
        ++ "a1fa1ra21a1lb27b2db0ob28b08b1sb0kb1ob2gb0qb2ec2ac1u"
    , "144434454445443553535533555724746764742823865832856825863836852814874841847913957975931915973951"
        ++ "937926966922962a12a72a27a61a76a67a16a21a40a04a85a84b03b48b83b30b58b38b05b50b71b11b17b28b02b86b60"
        ++ "b68b77b06c20c82c70c01c07c78c18c87c81c10d80d08d88d00"
    , "444454443445434455435453433663665625623624636664652656642632646662626622666715775773737713757751"
        ++ "731774714741747776812827867872861821816877971911917950930985905903958983938940906902968920904986"
        ++ "982928984960948a10a18a70a81a78a87a07a01b88b08b00b80"
    , "100310301411621612620602731713722730703823832814841815851833824804840942925952905961950916943935"
        ++ "934953926962917a36a06a60a44a71a45a72a54a63a27a73a64a55a46a37b70b07b65b56b74b47b57b75c76c66c67c77"
    , "311421410412401422500520502531513532523633641614642624630603643634652751725715753735744754704745"
        ++ "740726762761716836863855850864805846871872827865873817856837966974960947906975976967a57a70a07a77"
    , "100310301411621612620602731722713830803823832814841824815942933904940951925916934952961943a05a26"
        ++ "a50a17a35a18a81a44a53a62a71a06a82a28a36a27a45a91a19a72b60b54b63b83b07b92b38b46b37b08ba1b64b29b55"
        ++ "b80b70b73ba2b93b84b1ab74b65b56b48b47b39bb1b58b90b85ca3c2ac09cb2c94c66cc1c49c86c1bc95ca4c57c75c2b"
        ++ "c1ccc2cb3c3ac59c67c87cb4c0ac76cc3ca0ca5c4ac68c2cc96c97c4bcb0c69c3bc5ad88d78dc5d3cdb5d77dc4db6da6"
        ++ "d4cd79d5bd0bdc6d6adc0da7d5cd7ad98d0cdb7d89d99da8d7bdc7d6bd8bdb8d7cd6ce8aea9e8ce9ae9be9ceabec9eaa"
        ++ "eb9ec8ebaecaecbfacfbbfbcfcc"
    , "411412421522510501513532531523533620602624642614641600643634630603644625652715751753735754745762"
        ++ "726763740761704716736755764746865872837827856882873850871805881817883874847828866875818838884848"
        ++ "8578858589769679929609689939399919299069869949499a29199779879959789a39599a492a9a193a99696998094a"
        ++ "9709b2a79ab3aa6a1aab1a97a07a88aa5a3ba5aa89ab5a08ab4a2ba7aa6aaa7a4ba1bac2a98ac3ab6a5bac4ab7ac5a3c"
        ++ "a6ba90aa8aa0ac1a09a4ca99ac6a2ca8ab9ab1cbb8bc7b7bb5cb6cba9b8bbc8b0ab7cbb0baabb9bbab0bbbbb9bbabbc0"
        ++ "b8ccc9cacc9ccbcccbc0cccaccc"
    , "4004115gg510501521512522613631632620623602633741714742724743734730703751752725744715753735754845"
        ++ "86282686186383681684g83g8g58g38g48648g684084680482g85585g8g78g28g882787283786585686g8ga8738718g9"
        ++ "87g81g8178478gb8748gc88g8g186689g8288578ag8gd8838828388508ge8bg8758488678768059849gf9cg9189819eg"
        ++ "9589dg9399859779299869929939fg9499689609949599879789199a39069a299199594a92a99693a9699a49889a5997"
        ++ "9b391a9709a697993b95a9a194b9b29d296a9d392b9g095b9b5ab4a98a7aa89a0ga4da07a3dab6ad1ad4ac3a2dad5a8a"
        ++ "a6baa8aa7ae2ac4a1ba4cab1a3ca1dac2a7ba3ea5ca5dae4a4eab7ae3ac5ad6ac6a80ab8a2ca99ae5a6daaaaf2a8ba9a"
        ++ "ae6aa9a5eab9ae1a2ea6ca1cad8a08ad7a7cac7a7daf3ac1a6ea2faf5af4a1ea9ba4fae7a8dad9a8ca5fa3faababaac8"
        ++ "af6af7a8eaf1a7ea90a09a9da9cac9ae8aadae9acaa6fa7fb9ebf8bbbbbeb1fbacbaebdbbdabbdbbcb8fbebbdcbcdbf9"
        ++ "beaba0bcbb9fb0abccbb0bcebafbddb0dbecbfabfbbbfbedbd0b0bbdebfcbfdbcfbe0beebdfbc0befc0ec0ccfecf0c0f"
        ++ "cff"
    ]
        |> List.map Bits.makeTable
        |> Array.fromList
