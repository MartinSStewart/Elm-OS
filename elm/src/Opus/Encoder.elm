module Opus.Encoder exposing (Encoder, encode, frameSize, init)

{-| Makes Opus (RFC 6716) packets of sound for at-chat's calls: mono, 48 kHz, 20 ms each, 64 kbit/s.

From libopus 1.5.2's CELT encoder (BSD licence, see THIRD_PARTY.md), with the plainest choice wherever the
format leaves one to the encoder: every packet is as long, is one long block (no short ones for sudden sounds), has no
pitch filter, and gets its bits where the standard allocation puts them.

@docs Encoder, encode, frameSize, init

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Encode
import FlatArray
import Opus


{-| What the next packet needs from the ones before it.
-}
type alias Encoder =
    { -- The last samples of the frame before, which this one overlaps
      overlap : List Float
    , -- The last sample, for making high sounds louder than low ones.
      lastSample : Float
    , -- What the microphone says when all is quiet
      offset : Float
    , -- Each band's energy, as the decoder knows it. Empty before the first packet.
      energy : Array Float
    }


init : Encoder
init =
    { overlap = List.repeat Opus.overlap 0, lastSample = 0, offset = 0, energy = Array.empty }


{-| The samples in a packet.
-}
frameSize : Int
frameSize =
    960


bandCount : Int
bandCount =
    21


{-| A frame is 2 ^ lm times 120 samples.
-}
lm : Int
lm =
    3


{-| Of a packet, without its first byte: 64 kbit/s.
-}
packetBytes : Int
packetBytes =
    159


packetBits : Int
packetBits =
    packetBytes * 8


{-| How numbers are spread within a band (SPREAD_NORMAL).
-}
spread : Int
spread =
    2


{-| The packet of `frameSize` samples from -1 to 1.
-}
encode : List Float -> Encoder -> ( Bytes, Encoder )
encode samples encoder =
    let
        emphasized : { done : List Float, offset : Float, last : Float }
        emphasized =
            List.foldl
                (\sample { done, offset, last } ->
                    let
                        newOffset : Float
                        newOffset =
                            offset + 0.0004 * (sample - offset)

                        x : Float
                        x =
                            32768 * (sample - newOffset)
                    in
                    { done = x - 0.8500061 * last :: done, offset = newOffset, last = x }
                )
                { done = [], offset = encoder.offset, last = encoder.lastSample }
                samples

        frequencies : Array Float
        frequencies =
            encoder.overlap ++ List.reverse emphasized.done |> FlatArray.fromList |> Opus.forwardMdct frameSize 0

        bands : List { energy : Float, shape : Array Float }
        bands =
            List.map
                (\i ->
                    let
                        own : Array Float
                        own =
                            Array.slice (8 * Opus.band i) (8 * Opus.band (i + 1)) frequencies

                        amplitude : Float
                        amplitude =
                            sqrt (1.0e-27 + Array.foldl (\x sum -> sum + x * x) 0 own)
                    in
                    { energy = logBase 2 amplitude - (FlatArray.get i Opus.eMeans |> Maybe.withDefault 0)
                    , shape = Array.map (\x -> x / amplitude) own
                    }
                )
                (List.range 0 (bandCount - 1))

        isFirst : Bool
        isFirst =
            Array.isEmpty encoder.energy

        -- Not silence, no pitch filter, one long block, and whether the energies are told without the last ones
        ( coarse, afterCoarse ) =
            start
                |> putBit 15 False
                |> putBit 1 False
                |> putBit 3 False
                |> putBit 3 isFirst
                |> putCoarseEnergy isFirst
                    (List.map .energy bands)
                    (if isFirst then
                        Array.repeat bandCount 0

                     else
                        encoder.energy
                    )

        -- The time resolution isn't changed in any band, no band gets extra bits, and the low ones get no more than usual.
        beforeAllocation : Writer
        beforeAllocation =
            List.foldl
                (\i writer ->
                    putBit
                        (if i == 0 then
                            4

                         else
                            5
                        )
                        False
                        writer
                )
                afterCoarse
                (List.range 0 (bandCount - 1))
                |> putBetween 9 30 32
                |> (\writer -> List.foldl (\_ -> putBit 6 False) writer (List.range 0 (bandCount - 1)))
                |> putBetween 41 87 128

        ( allocation, tellsBands ) =
            Opus.allocationFor
                { totalBits = beforeAllocation.totalBits, rng = beforeAllocation.rng }
                packetBytes
                bandCount
                (Opus.caps lm)
                5
                (8 * packetBits - tellFrac beforeAllocation - 1)
                lm

        ( fine, afterFine ) =
            putFineEnergy allocation.fineQuant
                coarse
                (if tellsBands then
                    putBit 1 True beforeAllocation

                 else
                    beforeAllocation
                )

        ( energies, finished ) =
            putShapes allocation (List.map .shape bands) afterFine
                |> putRestOfEnergy allocation fine
    in
    ( finish finished
    , { overlap = List.take Opus.overlap emphasized.done |> List.reverse
      , lastSample = emphasized.last
      , offset = emphasized.offset
      , energy = List.map .known energies |> Array.fromList
      }
    )



-- WRITING (entenc.c)


{-| Numbers go to the front of a packet as a place in a range that gets ever narrower, and plain bits to its end.
-}
type alias Writer =
    { -- Bytes, the last first
      front : List Int
    , low : Int
    , rng : Int
    , -- Bytes, in the order they will be in
      back : List Int
    , backWindow : Int
    , backBits : Int
    , totalBits : Int
    }


start : Writer
start =
    { front = [], low = 0, rng = 2147483648, back = [], backWindow = 0, backBits = 0, totalBits = 33 }


tell : Writer -> Int
tell writer =
    writer.totalBits - Opus.ilog writer.rng


tellFrac : Writer -> Int
tellFrac writer =
    Opus.tellFrac writer.totalBits writer.rng


normalize : Writer -> Writer
normalize writer =
    List.foldl
        (\_ w ->
            if w.rng <= 8388608 then
                { w
                    | front = putByte (Opus.over w.low 8388608) w.front
                    , low = modBy 2147483648 (w.low * 256)
                    , rng = w.rng * 256
                    , totalBits = w.totalBits + 8
                }

            else
                w
        )
        writer
        [ 1, 2, 3, 4 ]


{-| A byte, or one and a carry: 256 or more.
-}
putByte : Int -> List Int -> List Int
putByte value front =
    Bitwise.and 255 value
        :: (if value >= 256 then
                carry front

            else
                front
           )


carry : List Int -> List Int
carry front =
    case front of
        255 :: rest ->
            0 :: carry rest

        last :: rest ->
            last + 1 :: rest

        [] ->
            []


{-| A number whose part of the range is from `from` to `to`, of `total`.
-}
putBetween : Int -> Int -> Int -> Writer -> Writer
putBetween from to total writer =
    let
        each : Int
        each =
            Opus.over writer.rng total
    in
    normalize
        (if from > 0 then
            { writer | low = writer.low + writer.rng - each * (total - from), rng = each * (to - from) }

         else
            { writer | rng = writer.rng - each * (total - to) }
        )


{-| A bit that is True with a probability of 1 / 2 ^ `rarity`.
-}
putBit : Int -> Bool -> Writer -> Writer
putBit rarity bit writer =
    let
        part : Int
        part =
            Opus.over writer.rng (Opus.pow2 rarity)
    in
    normalize
        (if bit then
            { writer | low = writer.low + writer.rng - part, rng = part }

         else
            { writer | rng = writer.rng - part }
        )


putBits : Int -> Int -> Writer -> Writer
putBits count value writer =
    let
        bits : Int
        bits =
            writer.backBits + count

        window : Int
        window =
            writer.backWindow + value * Opus.pow2 writer.backBits

        -- At most 7 bits were left, and at most 24 come.
        full : Int
        full =
            bits // 8
    in
    { writer
        | back =
            List.foldl
                (\i done -> modBy 256 (Opus.over window (Opus.pow2 (8 * i))) :: done)
                writer.back
                (List.range 0 (full - 1))
        , backWindow = Opus.over window (Opus.pow2 (8 * full))
        , backBits = bits - 8 * full
        , totalBits = writer.totalBits + count
    }


{-| A number from 0 to before `total`, each as likely.
-}
putUint : Int -> Int -> Writer -> Writer
putUint total value writer =
    let
        bits : Int
        bits =
            Opus.ilog (total - 1)
    in
    if bits > 8 then
        let
            unit : Int
            unit =
                Opus.pow2 (bits - 8)

            high : Int
            high =
                Opus.over value unit
        in
        writer
            |> putBetween high (high + 1) (Opus.over (total - 1) unit + 1)
            |> putBits (bits - 8) (value - high * unit)

    else
        putBetween value (value + 1) total writer


{-| The packet: the fewest bytes that say where in the range it is, zeros, and the plain bits.
-}
finish : Writer -> Bytes
finish writer =
    let
        ending : Int -> { count : Int, end : Int, fits : Bool }
        ending bitCount =
            let
                unit : Int
                unit =
                    Opus.pow2 (31 - bitCount)

                top : Int
                top =
                    Opus.over (writer.low + unit - 1) unit * unit
            in
            { count = bitCount, end = top, fits = top + unit - 1 < writer.low + writer.rng }

        shortest : { count : Int, end : Int, fits : Bool }
        shortest =
            ending (32 - Opus.ilog writer.rng)

        { count, end } =
            if shortest.fits then
                shortest

            else
                ending (shortest.count + 1)

        endBytes : Int
        endBytes =
            (count + 7) // 8

        front : List Int
        front =
            List.foldl
                (\_ ( done, left ) -> ( putByte (Opus.over left 8388608) done, modBy 2147483648 (left * 256) ))
                ( writer.front, end )
                (List.range 1 endBytes)
                |> Tuple.first

        room : Int
        room =
            packetBytes - List.length front - List.length writer.back

        -- The plain bits that don't fill a byte are in the lowest bits of the one before the others.
        middle : List Int
        middle =
            if room > 0 then
                List.repeat (room - 1) 0 ++ [ writer.backWindow ]

            else
                []

        packed : List Int
        packed =
            case front of
                last :: rest ->
                    if room <= 0 then
                        Bitwise.or last (modBy (Opus.pow2 (8 * endBytes - count)) writer.backWindow) :: rest

                    else
                        front

                [] ->
                    []
    in
    -- 20 ms of one channel with all bands (configuration 31), one frame.
    248
        :: List.reverse packed
        ++ middle
        ++ writer.back
        |> List.map Bytes.Encode.unsignedInt8
        |> Bytes.Encode.sequence
        |> Bytes.Encode.encode



-- ENERGY (quant_bands.c, laplace.c)


{-| A band's energy as the decoder knows it so far, and how much more it is.
-}
type alias BandEnergy =
    { known : Float, missing : Float }


putCoarseEnergy : Bool -> List Float -> Array Float -> Writer -> ( List BandEnergy, Writer )
putCoarseEnergy isFirst energies old writer =
    let
        ( fromLast, fromBand ) =
            if isFirst then
                ( 0, 4915 / 32768 )

            else
                ( 0.5, 6554 / 32768 )

        model : Int
        model =
            if isFirst then
                lm * 84 + 42

            else
                lm * 84

        step :
            Float
            -> { i : Int, done : List BandEnergy, previous : Float, writer : Writer }
            -> { i : Int, done : List BandEnergy, previous : Float, writer : Writer }
        step energy state =
            let
                before : Float
                before =
                    Opus.atF state.i old

                expected : Float
                expected =
                    fromLast * max -9 before + state.previous

                -- It mustn't fall too fast.
                lowest : Float
                lowest =
                    max -28 before - 16

                nearest : Int
                nearest =
                    floor (energy - expected + 0.5)

                wanted : Int
                wanted =
                    if nearest < 0 && energy < lowest then
                        min 0 (nearest + floor (lowest - energy))

                    else
                        nearest

                ( steps, after ) =
                    putLaplace
                        (128 * Opus.at (model + 2 * state.i) Opus.energyModel)
                        (64 * Opus.at (model + 2 * state.i + 1) Opus.energyModel)
                        wanted
                        state.writer
            in
            { i = state.i + 1
            , done = { known = expected + toFloat steps, missing = energy - expected - toFloat steps } :: state.done
            , previous = state.previous + toFloat steps - fromBand * toFloat steps
            , writer = after
            }

        end : { i : Int, done : List BandEnergy, previous : Float, writer : Writer }
        end =
            List.foldl step { i = 0, done = [], previous = 0, writer = writer } energies
    in
    ( List.reverse end.done, end.writer )


{-| A number that is likely small, and what it became: it can only be so big.
-}
putLaplace : Int -> Int -> Int -> Writer -> ( Int, Writer )
putLaplace zero decay value writer =
    if value == 0 then
        ( 0, putBetween 0 zero 32768 writer )

    else
        let
            size : Int
            size =
                abs value

            decaying : Int -> { from : Int, width : Int, i : Int } -> { from : Int, width : Int, i : Int }
            decaying _ state =
                if state.width > 0 && state.i < size then
                    { from = state.from + 2 * state.width + 2
                    , width = Bitwise.shiftRightBy 15 (2 * state.width * decay)
                    , i = state.i + 1
                    }

                else
                    state

            found : { from : Int, width : Int, i : Int }
            found =
                List.foldl decaying
                    { from = zero, width = Bitwise.shiftRightBy 15 ((32768 - 32 - zero) * (16384 - decay)), i = 1 }
                    (List.range 1 size)

            negative : Int
            negative =
                if value < 0 then
                    1

                else
                    0

            sign : Int
            sign =
                1 - 2 * negative
        in
        if found.width > 0 then
            let
                from : Int
                from =
                    found.from + (1 - negative) * (found.width + 1)
            in
            ( value, putBetween from (from + found.width + 1) 32768 writer )

        else
            let
                -- All after this are as rare.
                more : Int
                more =
                    min (size - found.i) (Bitwise.shiftRightBy 1 (32768 - found.from + negative) - 1)

                from : Int
                from =
                    found.from + 2 * more + 1 - negative
            in
            ( sign * (found.i + more), putBetween from (from + min 1 (32768 - from)) 32768 writer )


putFineEnergy : Array Int -> List BandEnergy -> Writer -> ( List BandEnergy, Writer )
putFineEnergy fineBits bands before =
    List.foldl
        (\( i, band ) ( done, writer ) ->
            let
                bits : Int
                bits =
                    Opus.getI i fineBits
            in
            if bits <= 0 then
                ( band :: done, writer )

            else
                let
                    value : Int
                    value =
                        clamp 0 (Opus.pow2 bits - 1) (floor ((band.missing + 0.5) * toFloat (Opus.pow2 bits)))
                in
                ( moved ((toFloat value + 0.5) / toFloat (Opus.pow2 bits) - 0.5) band :: done
                , putBits bits value writer
                )
        )
        ( [], before )
        (List.indexedMap Tuple.pair bands)
        |> Tuple.mapFirst List.reverse


moved : Float -> BandEnergy -> BandEnergy
moved by band =
    { known = band.known + by, missing = band.missing - by }


{-| The bits that are left go to the energies, one each, the bands that need it most first.
-}
putRestOfEnergy : Opus.Allocation -> List BandEnergy -> Writer -> ( List BandEnergy, Writer )
putRestOfEnergy allocation bands before =
    let
        go : Bool -> ( List BandEnergy, Writer ) -> ( List BandEnergy, Writer )
        go late ( all, first ) =
            List.foldl
                (\( i, band ) ( done, writer ) ->
                    let
                        bits : Int
                        bits =
                            Opus.getI i allocation.fineQuant
                    in
                    if
                        packetBits
                            - tell writer
                            < 1
                            || bits
                            >= 8
                            || (Array.get i allocation.finePriority |> Maybe.withDefault False)
                            /= late
                    then
                        ( band :: done, writer )

                    else if band.missing < 0 then
                        ( moved (-0.25 / toFloat (Opus.pow2 bits)) band :: done, putBits 1 0 writer )

                    else
                        ( moved (0.25 / toFloat (Opus.pow2 bits)) band :: done, putBits 1 1 writer )
                )
                ( [], first )
                (List.indexedMap Tuple.pair all)
                |> Tuple.mapFirst List.reverse
    in
    go True (go False ( bands, before ))



-- SHAPES (bands.c, vq.c, cwrs.c)


type alias ShapeState =
    { writer : Writer
    , -- Eighths of bits
      remaining : Int
    }


{-| Each band's numbers, without their energy.
-}
putShapes : Opus.Allocation -> List (Array Float) -> Writer -> Writer
putShapes allocation shapes before =
    List.foldl
        (\( i, shape ) ( writer, lastBalance ) ->
            let
                used : Int
                used =
                    tellFrac writer

                balance : Int
                balance =
                    if i == 0 then
                        lastBalance

                    else
                        lastBalance - used

                remaining : Int
                remaining =
                    8 * packetBits - used - 1

                pulses : Int
                pulses =
                    Opus.getI i allocation.pulses

                bits : Int
                bits =
                    if i < allocation.codedBands then
                        clamp 0 16383 (min (remaining + 1) (pulses + balance // min 3 (allocation.codedBands - i)))

                    else
                        0
            in
            ( putPart i bits lm shape { writer = writer, remaining = remaining } |> .writer
            , balance + pulses + used
            )
        )
        ( before, allocation.balance )
        (List.indexedMap Tuple.pair shapes)
        |> Tuple.first


{-| Some of a band's numbers: as pulses, or when there are more bits than those can use, as how the halves compare
and then each half.
-}
putPart : Int -> Int -> Int -> Array Float -> ShapeState -> ShapeState
putPart i bits level shape state =
    let
        size : Int
        size =
            Array.length shape
    in
    if level > -1 && bits > Opus.cacheAt level i (Opus.cacheAt level i 0) + 12 && size > 2 then
        let
            half : Int
            half =
                size // 2

            first : Array Float
            first =
                Array.slice 0 half shape

            second : Array Float
            second =
                Array.slice half size shape

            angle : { angle : Int, used : Int, writer : Writer }
            angle =
                putAngle i half bits (level - 1) first second state.writer

            left : Int
            left =
                bits - angle.used

            delta : Int
            delta =
                if angle.angle == 0 then
                    -16384

                else if angle.angle == 16384 then
                    16384

                else
                    Opus.fracMul16 ((half - 1) * 128)
                        (Opus.bitexactLog2tan (Opus.bitexactCos (16384 - angle.angle)) (Opus.bitexactCos angle.angle))

            firstBits : Int
            firstBits =
                clamp 0 left ((left - delta) // 2)

            secondBits : Int
            secondBits =
                left - firstBits

            before : ShapeState
            before =
                { writer = angle.writer, remaining = state.remaining - angle.used }

            -- What the half that goes first didn't use goes to the other one, unless there is nothing in that.
            afterFirst : Int -> Int -> Int -> ShapeState -> Int
            afterFirst own other emptyAngle after =
                let
                    unused : Int
                    unused =
                        own - (before.remaining - after.remaining)
                in
                if unused > 24 && angle.angle /= emptyAngle then
                    other + unused - 24

                else
                    other
        in
        if firstBits >= secondBits then
            let
                after : ShapeState
                after =
                    putPart i firstBits (level - 1) first before
            in
            putPart i (afterFirst firstBits secondBits 0 after) (level - 1) second after

        else
            let
                after : ShapeState
                after =
                    putPart i secondBits (level - 1) second before
            in
            putPart i (afterFirst secondBits firstBits 16384 after) (level - 1) first after

    else
        let
            wanted : Int
            wanted =
                Opus.bits2pulses i level bits

            ( fitting, remaining ) =
                Opus.fitPulses 64 i level wanted (state.remaining - Opus.pulses2bits i level wanted)
        in
        { writer =
            if fitting == 0 then
                state.writer

            else
                putPulses (Opus.getPulses fitting) shape state.writer
        , remaining = remaining
        }


{-| How loud the second half of a part is next to the first, as an angle: 0 is all in the first, 16384 all in the
second (compute_theta).
-}
putAngle :
    Int
    -> Int
    -> Int
    -> Int
    -> Array Float
    -> Array Float
    -> Writer
    -> { angle : Int, used : Int, writer : Writer }
putAngle i half bits level first second writer =
    let
        pulseCap : Int
        pulseCap =
            Opus.at i Opus.logN + level * 8

        steps : Int
        steps =
            Opus.computeQn half bits (Bitwise.shiftRightBy 1 pulseCap - 4) pulseCap

        amplitude : Array Float -> Float
        amplitude part =
            sqrt (1.0e-15 + Array.foldl (\x sum -> sum + x * x) 0 part)
    in
    if steps == 1 then
        { angle = 0, used = 0, writer = writer }

    else
        let
            step : Int
            step =
                Bitwise.shiftRightBy
                    14
                    (floor (0.5 + 16384 * 2 / pi * atan2 (amplitude second) (amplitude first)) * steps + 8192)

            middle : Int
            middle =
                Bitwise.shiftRightBy 1 steps

            total : Int
            total =
                (middle + 1) * (middle + 1)

            -- The middle is the likeliest.
            ( from, width ) =
                if step <= middle then
                    ( Bitwise.shiftRightBy 1 (step * (step + 1)), step + 1 )

                else
                    ( total - Bitwise.shiftRightBy 1 ((steps + 1 - step) * (steps + 2 - step)), steps + 1 - step )

            after : Writer
            after =
                putBetween from (from + width) total writer
        in
        { angle = step * 16384 // steps, used = tellFrac after - tellFrac writer, writer = after }


{-| Numbers as this many pulses: whole numbers whose sizes add up to that, in the same proportions.
-}
putPulses : Int -> Array Float -> Writer -> Writer
putPulses count shape writer =
    let
        size : Int
        size =
            Array.length shape
    in
    Opus.rotateForward shape size 1 count spread
        |> Array.toList
        |> pulsesOf count size
        |> pulseNumber
        |> (\number -> putUint (Opus.u size count + Opus.u size (count + 1)) number writer)


type alias Pulse =
    { x : Float, pulses : Int, negative : Bool }


{-| The pulses nearest to the direction of the numbers (op_pvq_search).
-}
pulsesOf : Int -> Int -> List Float -> List Int
pulsesOf count size numbers =
    let
        sum : Float
        sum =
            List.foldl (\x total -> total + abs x) 0 numbers

        -- Most of them can be told at once when there are many.
        each : Float
        each =
            if count > size // 2 && sum > 1.0e-15 then
                (toFloat count + 0.8) / sum

            else
                0

        placed : List Pulse
        placed =
            List.map (\x -> { x = abs x, pulses = floor (each * abs x), negative = x < 0 }) numbers

        left : Int
        left =
            count - List.foldl (\pulse total -> total + pulse.pulses) 0 placed

        product : Float
        product =
            List.foldl (\pulse total -> total + pulse.x * toFloat pulse.pulses) 0 placed

        squares : Float
        squares =
            List.foldl (\pulse total -> total + toFloat (pulse.pulses * pulse.pulses)) 0 placed
    in
    addPulses left product squares placed
        |> List.map
            (\pulse ->
                if pulse.negative then
                    -pulse.pulses

                else
                    pulse.pulses
            )


{-| Adds the rest one at a time, each where it brings the direction nearest.
-}
addPulses : Int -> Float -> Float -> List Pulse -> List Pulse
addPulses left product squares pulses =
    if left <= 0 then
        pulses

    else
        let
            best : { i : Int, score : Float, at : Int, x : Float, squares : Float }
            best =
                List.foldl
                    (\pulse found ->
                        let
                            newProduct : Float
                            newProduct =
                                product + pulse.x

                            newSquares : Float
                            newSquares =
                                squares + 1 + 2 * toFloat pulse.pulses

                            score : Float
                            score =
                                newProduct * newProduct / newSquares
                        in
                        if score > found.score then
                            { i = found.i + 1, score = score, at = found.i, x = pulse.x, squares = newSquares }

                        else
                            { found | i = found.i + 1 }
                    )
                    { i = 0, score = -1, at = 0, x = 0, squares = squares + 1 }
                    pulses
        in
        addPulses (left - 1)
            (product + best.x)
            best.squares
            (List.indexedMap
                (\i pulse ->
                    if i == best.at then
                        { pulse | pulses = pulse.pulses + 1 }

                    else
                        pulse
                )
                pulses
            )


{-| Which of all ways to place the pulses this is (icwrs).
-}
pulseNumber : List Int -> Int
pulseNumber pulses =
    List.foldr
        (\value { places, after, number } ->
            { places = places + 1
            , after = after + abs value
            , number =
                (if places == 0 then
                    0

                 else
                    number + Opus.u (places + 1) after
                )
                    + (if value >= 0 then
                        0

                       else if places == 0 then
                        1

                       else
                        Opus.u (places + 1) (after + abs value + 1)
                      )
            }
        )
        { places = 0, after = 0, number = 0 }
        pulses
        |> .number
