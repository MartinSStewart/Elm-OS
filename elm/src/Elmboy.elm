module Elmboy exposing (APU, CPU, Cartridge, DutyCycle, GameBoy, GameBoyButton(..), GameBoyScreen, Joypad, MBC1BankingMode, MemoryAddress, MemoryBankController, Mode, NoiseChannel, PPU, PPUInterrupt, PulseChannel, RAM, Sprite, Timer, WaveChannel, WidthMode, cartridgeFromBytes, crashReport, drainBuffers, emulateCycles, gameBoyInit, mmuReadWord8, serializePixelBatches, setButtonStatus)

{-| A Game Boy emulator: elmboy (<https://github.com/Malax/elmboy>) by Manuel Fuchs (Malax).

Unlike the rest of Elm OS this module is not under the MIT license but elmboy's own, the GNU
Affero General Public License, version 3 or later (licenses/elmboy-LICENSE; see THIRD\_PARTY.md).

Changed for Elm OS in December 2026: elmboy's modules are merged into this one (each is a section
below; a name that two of them had got its section's name in front), what only its web page used
is left out, the RAM's first contents don't come from elm/random, a cartridge has as much RAM as
its header says, cartridges that rumble work (without rumbling), the window layer is drawn from
its own first column, with every line as long as the screen is wide, a sprite 16 pixels high takes
both its tiles from the pair its tile number is in, and the timer and the sound
channels follow the hardware more closely (the timer's restart value, the divider, the wave
channel's pitch and sample order, noise that gets louder, short noise, volume changes during a note).

It is written for speed in places, such as the functions that set one field by listing them all.
The PPU, the timer and the sound are moved on only when something happens in them, not after
every instruction (catchUp), a halted CPU skips to the next such moment, lines are drawn from
pixels packed 16 to an Int, and running an opcode builds no functions.

-}

import Array exposing (Array)
import Bitwise
import Dict
import Hex



-- CONSTANTS


bit0Mask : Int
bit0Mask =
    0x01


bit1Mask : Int
bit1Mask =
    0x02


bit2Mask : Int
bit2Mask =
    0x04


bit3Mask : Int
bit3Mask =
    0x08


bit4Mask : Int
bit4Mask =
    0x10


bit5Mask : Int
bit5Mask =
    0x20


bit6Mask : Int
bit6Mask =
    0x40


bit7Mask : Int
bit7Mask =
    0x80


cyclesPerSecond : Int
cyclesPerSecond =
    4 * 1024 * 1024


outputSampleRate : Int
outputSampleRate =
    44100



-- TYPES


type alias MemoryAddress =
    Int



-- UTIL


byteToSignedInt : Int -> Int
byteToSignedInt value =
    let
        sanitizedByte =
            Bitwise.and 0xFF value
    in
    if Bitwise.and bit7Mask sanitizedByte == bit7Mask then
        negate (Bitwise.and 0xFF (Bitwise.complement sanitizedByte) + 1)

    else
        value


boolToBit : Bool -> Int
boolToBit value =
    if value then
        0x01

    else
        0x00



-- RAM


type RAM
    = RAM (Array Int)


ramInit : Int -> RAM
ramInit size =
    -- Real hardware starts with arbitrary values here. They are made up without Random, so
    -- that Elm OS needs no package for it.
    Array.initialize size (\i -> Bitwise.and 0xFF (Bitwise.shiftRightZfBy 3 ((i + 1) * 40503))) |> RAM


initZero : Int -> RAM
initZero size =
    Array.repeat size 0x00 |> RAM


ramReadWord8 : RAM -> MemoryAddress -> Int
ramReadWord8 (RAM array) address =
    case Array.get address array of
        Just value ->
            value

        Nothing ->
            0xFF


ramWriteWord8 : MemoryAddress -> Int -> RAM -> RAM
ramWriteWord8 address value (RAM array) =
    Array.set address value array |> RAM


readWord8Slice : RAM -> Int -> Int -> Array Int
readWord8Slice (RAM array) start length =
    Array.slice start (start + length) array



-- CPU FLAGREGISTER


type Flag
    = Zero
    | Subtract
    | HalfCarry
    | Carry


type alias FlagsRegisterDelta =
    Int -> Int


type FlagDelta
    = Unchanged
    | Complemented
    | StaticValue Bool


modifyFlags : FlagDelta -> FlagDelta -> FlagDelta -> FlagDelta -> FlagsRegisterDelta
modifyFlags z n h c flags =
    let
        zValue =
            resolveDelta z zeroMask flags

        nValue =
            resolveDelta n subtractMask flags

        hValue =
            resolveDelta h halfCarryMask flags

        cValue =
            resolveDelta c carryMask flags
    in
    Bitwise.or (Bitwise.or zValue nValue) (Bitwise.or hValue cValue)


resolveDelta : FlagDelta -> Int -> Int -> Int
resolveDelta delta mask flags =
    case delta of
        Unchanged ->
            Bitwise.and flags mask

        StaticValue True ->
            mask

        StaticValue False ->
            0x00

        Complemented ->
            if Bitwise.and flags mask == 0x00 then
                mask

            else
                0x00


setAllFlags : Bool -> Bool -> Bool -> Bool -> Int
setAllFlags z n h c =
    Bitwise.or
        (Bitwise.or
            (if z then
                zeroMask

             else
                0x00
            )
            (if n then
                subtractMask

             else
                0x00
            )
        )
        (Bitwise.or
            (if h then
                halfCarryMask

             else
                0x00
            )
            (if c then
                carryMask

             else
                0x00
            )
        )


setFlag : Flag -> Bool -> FlagsRegisterDelta
setFlag flag value =
    let
        mask =
            maskByFlag flag
    in
    if value then
        Bitwise.or mask

    else
        Bitwise.and (Bitwise.complement mask)


getFlag : Flag -> Int -> Bool
getFlag flag flags =
    Bitwise.and (maskByFlag flag) flags > 0



-- Internal


maskByFlag : Flag -> Int
maskByFlag flag =
    case flag of
        Zero ->
            zeroMask

        Subtract ->
            subtractMask

        HalfCarry ->
            halfCarryMask

        Carry ->
            carryMask


zeroMask : Int
zeroMask =
    Bitwise.shiftLeftBy 7 0x01


subtractMask : Int
subtractMask =
    Bitwise.shiftLeftBy 6 0x01


halfCarryMask : Int
halfCarryMask =
    Bitwise.shiftLeftBy 5 0x01


carryMask : Int
carryMask =
    Bitwise.shiftLeftBy 4 0x01



-- ALU


type alias ALUResultWithFlagModification =
    ( Int, FlagsRegisterDelta )


type alias ALUResultWithFlags =
    ( Int, Flags )


type alias ALUResult =
    Int


type alias Flags =
    Int


aluSwap : Int -> ALUResultWithFlags
aluSwap value =
    let
        result =
            Bitwise.shiftLeftBy 4 (Bitwise.and 0x0F value) + Bitwise.shiftRightZfBy 4 (Bitwise.and 0xF0 value)

        maskedResult =
            Bitwise.and 0xFF result

        zeroFlag =
            maskedResult == 0x00
    in
    ( result, setAllFlags zeroFlag False False False )


aluAdc : Int -> Int -> Flags -> ALUResultWithFlags
aluAdc operand1 operand2 flags =
    let
        carry =
            if getFlag Carry flags then
                0x01

            else
                0x00

        result =
            operand1 + operand2 + carry

        maskedResult =
            Bitwise.and 0xFF result

        zeroFlag =
            maskedResult == 0x00

        halfCarryFlag =
            Bitwise.and 0x0F operand1 + Bitwise.and 0x0F operand2 + carry > 0x0F

        carryFlag =
            result > 0xFF
    in
    ( maskedResult, setAllFlags zeroFlag False halfCarryFlag carryFlag )


aluSbc : Int -> Int -> Flags -> ALUResultWithFlags
aluSbc operand1 operand2 flags =
    let
        carry =
            if getFlag Carry flags then
                0x01

            else
                0x00

        result =
            operand1 - operand2 - carry

        maskedResult =
            Bitwise.and 0xFF result

        zeroFlag =
            maskedResult == 0x00

        halfCarryFlag =
            Bitwise.and
                (Bitwise.xor (Bitwise.xor operand1 operand2) maskedResult)
                (Bitwise.shiftLeftBy 4 1)
                /= 0x00

        carryFlag =
            result < 0x00
    in
    ( maskedResult, setAllFlags zeroFlag True halfCarryFlag carryFlag )


aluAdd : Int -> Int -> ALUResultWithFlags
aluAdd operand1 operand2 =
    let
        result =
            operand1 + operand2

        maskedResult =
            Bitwise.and 0xFF result

        zeroFlag =
            maskedResult == 0x00

        carryFlag =
            result > 0xFF

        halfCarryFlag =
            Bitwise.and 0x0F operand1 + Bitwise.and 0x0F operand2 > 0x0F
    in
    ( maskedResult, setAllFlags zeroFlag False halfCarryFlag carryFlag )


aluSub : Int -> Int -> ALUResultWithFlags
aluSub operand1 operand2 =
    let
        result =
            operand1 - operand2

        maskedResult =
            Bitwise.and 0xFF result

        zeroFlag =
            maskedResult == 0x00

        carryFlag =
            operand1 < operand2

        halfCarryFlag =
            Bitwise.and 0x0F operand1 < Bitwise.and 0x0F operand2
    in
    ( maskedResult, setAllFlags zeroFlag True halfCarryFlag carryFlag )


aluInc : Int -> Flags -> ALUResultWithFlags
aluInc operand flags =
    let
        maskedResult =
            Bitwise.and 0xFF (operand + 1)

        halfCarryFlag =
            Bitwise.and 0x0F operand + 1 > 0x0F
    in
    ( maskedResult
    , Bitwise.or (Bitwise.and flags carryMask) (setAllFlags (maskedResult == 0x00) False halfCarryFlag False)
    )


aluDec : Int -> Flags -> ALUResultWithFlags
aluDec operand flags =
    let
        maskedResult =
            Bitwise.and 0xFF (operand - 1)

        halfCarryFlag =
            Bitwise.and 0x0F operand == 0x00
    in
    ( maskedResult
    , Bitwise.or (Bitwise.and flags carryMask) (setAllFlags (maskedResult == 0x00) True halfCarryFlag False)
    )


aluAnd : Int -> Int -> ALUResultWithFlags
aluAnd operand1 operand2 =
    let
        result =
            Bitwise.and operand1 operand2

        maskedResult =
            Bitwise.and 0xFF result

        zeroFlag =
            maskedResult == 0
    in
    ( maskedResult, setAllFlags zeroFlag False True False )


aluOr : Int -> Int -> ALUResultWithFlags
aluOr operand1 operand2 =
    let
        result =
            Bitwise.or operand1 operand2

        maskedResult =
            Bitwise.and 0xFF result

        zeroFlag =
            maskedResult == 0
    in
    ( maskedResult, setAllFlags zeroFlag False False False )


aluXor : Int -> Int -> ALUResultWithFlags
aluXor operand1 operand2 =
    let
        result =
            Bitwise.xor operand1 operand2

        maskedResult =
            Bitwise.and 0xFF result

        zeroFlag =
            maskedResult == 0
    in
    ( maskedResult, setAllFlags zeroFlag False False False )


aluDaa : Int -> Flags -> ALUResultWithFlagModification
aluDaa operand1 flags =
    let
        subtractHalfCarry value =
            if getFlag HalfCarry flags then
                Bitwise.and (value - 0x06) 0xFF

            else
                value

        subtractCarry value =
            if getFlag Carry flags then
                Bitwise.and (value - 0x60) 0xFF

            else
                value

        additionHalfCarry value =
            if getFlag HalfCarry flags || Bitwise.and value 0x0F > 9 then
                value + 0x06

            else
                value

        additionCarry value =
            if getFlag Carry flags || value > 0x9F then
                value + 0x60

            else
                value

        result =
            if getFlag Subtract flags then
                operand1 |> subtractHalfCarry |> subtractCarry

            else
                operand1 |> additionHalfCarry |> additionCarry

        maskedResult =
            Bitwise.and 0xFF result

        {- Contrary to other opcodes, this flag is not set with the result of
           the carry, but only if the result is acutally a carry. That means if
           the carry flag was set prior to this opcode Bitwise.and the carry of this opcode
           is "no carry", the flag stays enabled.
        -}
        carryFlagDelta =
            if result > 0xFF then
                StaticValue True

            else
                Unchanged

        zeroFlag =
            maskedResult == 0x00
    in
    ( maskedResult, modifyFlags (StaticValue zeroFlag) Unchanged (StaticValue False) carryFlagDelta )


aluAdd16 : Int -> Int -> Flags -> ALUResultWithFlags
aluAdd16 operand1 operand2 flags =
    let
        result =
            operand1 + operand2

        maskedResult =
            Bitwise.and 0xFFFF result

        carryFlag =
            result > 0xFFFF

        halfCarryFlag =
            Bitwise.and 0x0FFF operand1 + Bitwise.and 0x0FFF operand2 > 0x0FFF
    in
    ( maskedResult, Bitwise.or (Bitwise.and flags zeroMask) (setAllFlags False False halfCarryFlag carryFlag) )


add16Signed8 : Int -> Int -> ALUResultWithFlags
add16Signed8 operand1 operand2 =
    let
        operandSigned =
            byteToSignedInt operand2

        result =
            operand1 + operandSigned

        maskedResult =
            Bitwise.and 0xFFFF result

        carryFlag =
            Bitwise.and 0xFF operand1 + Bitwise.and 0xFF operand2 > 0xFF

        halfCarryFlag =
            Bitwise.and 0x0F operand1 + Bitwise.and 0x0F operand2 > 0x0F
    in
    ( maskedResult, setAllFlags False False halfCarryFlag carryFlag )


aluInc16 : Int -> ALUResult
aluInc16 operand =
    Bitwise.and (operand + 1) 0xFFFF


aluDec16 : Int -> ALUResult
aluDec16 operand =
    Bitwise.and (operand - 1) 0xFFFF


aluBit : Int -> Int -> Flags -> Flags
aluBit index operand flags =
    let
        bitValue =
            Bitwise.and operand (Bitwise.shiftLeftBy index 0x01) > 0
    in
    Bitwise.or (Bitwise.and flags carryMask) (setAllFlags (not bitValue) False True False)


aluSet : Int -> Int -> ALUResult
aluSet index operand =
    operand
        |> Bitwise.or (Bitwise.shiftLeftBy index 0x01)
        |> Bitwise.and 0xFF


aluRes : Int -> Int -> ALUResult
aluRes index operand =
    operand
        |> Bitwise.and (Bitwise.shiftLeftBy index 0x01 |> Bitwise.complement)
        |> Bitwise.and 0xFF


aluCpl : Int -> ALUResultWithFlagModification
aluCpl operand =
    let
        result =
            Bitwise.complement operand

        maskedResult =
            Bitwise.and 0xFF result
    in
    ( maskedResult, modifyFlags Unchanged (StaticValue True) (StaticValue True) Unchanged )


aluRlc : Int -> ALUResultWithFlags
aluRlc operand =
    let
        rotatedValue =
            Bitwise.shiftRightZfBy 7 (Bitwise.and operand 0x80)

        result =
            Bitwise.shiftLeftBy 1 operand
                |> Bitwise.or rotatedValue
                |> Bitwise.and 0xFF

        carryFlag =
            rotatedValue > 0

        zeroFlag =
            result == 0x00
    in
    ( result, setAllFlags zeroFlag False False carryFlag )


aluRrc : Int -> ALUResultWithFlags
aluRrc operand =
    let
        rotatedValue =
            Bitwise.shiftLeftBy 7 (Bitwise.and operand 0x01)

        result =
            Bitwise.shiftRightZfBy 1 operand
                |> Bitwise.or rotatedValue
                |> Bitwise.and 0xFF

        carryFlag =
            rotatedValue > 0

        zeroFlag =
            result == 0x00
    in
    ( result, setAllFlags zeroFlag False False carryFlag )


aluRl : Int -> Flags -> ALUResultWithFlags
aluRl operand flags =
    let
        carry =
            if getFlag Carry flags then
                0x01

            else
                0x00

        result =
            Bitwise.shiftLeftBy 1 operand
                |> Bitwise.or carry
                |> Bitwise.and 0xFF

        carryFlag =
            Bitwise.and 0x80 operand > 0

        zeroFlag =
            result == 0x00
    in
    ( result, setAllFlags zeroFlag False False carryFlag )


aluRr : Int -> Flags -> ALUResultWithFlags
aluRr operand flags =
    let
        carry =
            if getFlag Carry flags then
                0x80

            else
                0x00

        result =
            Bitwise.shiftRightZfBy 1 operand
                |> Bitwise.or carry
                |> Bitwise.and 0xFF

        carryFlag =
            Bitwise.and 0x01 operand > 0

        zeroFlag =
            result == 0x00
    in
    ( result, setAllFlags zeroFlag False False carryFlag )


aluSla : Int -> ALUResultWithFlags
aluSla operand =
    let
        result =
            Bitwise.shiftLeftBy 1 operand
                |> Bitwise.and 0xFF

        zeroFlag =
            result == 0x00

        carryFlag =
            Bitwise.and 0x80 operand > 0
    in
    ( result, setAllFlags zeroFlag False False carryFlag )


aluSra : Int -> ALUResultWithFlags
aluSra operand =
    let
        signMask =
            Bitwise.and 0x80 operand

        result =
            Bitwise.shiftRightBy 1 operand
                |> Bitwise.or signMask
                |> Bitwise.and 0xFF

        zeroFlag =
            result == 0x00

        carryFlag =
            Bitwise.and 0x01 operand > 0
    in
    ( result, setAllFlags zeroFlag False False carryFlag )


aluSrl : Int -> ALUResultWithFlags
aluSrl operand =
    let
        result =
            Bitwise.shiftRightZfBy 1 operand
                |> Bitwise.and 0xFF

        zeroFlag =
            result == 0x00

        carryFlag =
            Bitwise.and 0x01 operand > 0
    in
    ( result, setAllFlags zeroFlag False False carryFlag )


aluRla : Int -> Flags -> ALUResultWithFlags
aluRla operand flags =
    aluRl operand flags
        |> Tuple.mapSecond (setFlag Zero False)


aluRra : Int -> Flags -> ALUResultWithFlags
aluRra operand flags =
    aluRr operand flags
        |> Tuple.mapSecond (setFlag Zero False)


aluRlca : Int -> ALUResultWithFlags
aluRlca operand =
    aluRlc operand
        |> Tuple.mapSecond (setFlag Zero False)


aluRrca : Int -> ALUResultWithFlags
aluRrca operand =
    aluRrc operand
        |> Tuple.mapSecond (setFlag Zero False)



-- APU CONSTANTS


cyclesPerSample : Int
cyclesPerSample =
    cyclesPerSecond // outputSampleRate


silence : Float
silence =
    0


{-| How many times a channel's timer ran out, given what is left of it. An instruction can take
longer than the shortest periods, so it can be more than once.
-}
timerSteps : Int -> Int -> Int
timerSteps period left =
    if left > 0 then
        0

    else
        1 + negate left // period


{-| What a channel's volume becomes when a game writes to its envelope register while a note
plays. Music does this to change the volume without starting the note over ("zombie mode"). The
register's bits change one after the other, and each change can move the volume.
-}
volumeAfterEnvelopeWrite : Bool -> Int -> Bool -> Int -> Int
volumeAfterEnvelopeWrite oldAdd oldPeriod newAdd volume =
    let
        adding =
            if oldAdd then
                if oldPeriod == 0 then
                    volume + 1

                else
                    volume

            else if oldPeriod == 0 then
                15 - volume

            else
                14 - volume
    in
    Bitwise.and 0x0F
        (if newAdd then
            adding

         else
            16 - adding
        )



-- APU NOISECHANNEL


type WidthMode
    = FifteenBit
    | SevenBit


type alias NoiseChannel =
    { bits : Int
    , width : WidthMode
    , clockShift : Int
    , divisor : Int
    , timerCounter : Int
    , enabled : Bool
    , volume : Int
    , lastShiftRegisterOutput : Float

    -- Volume Envelope
    , envelopeStartingVolume : Int
    , envelopeAdd : Bool
    , envelopePeriod : Int
    , envelopeCounter : Int

    -- Length
    , lengthCounter : Int
    , lengthEnabled : Bool
    }


noiseInit : NoiseChannel
noiseInit =
    { bits = 0xFFFF
    , width = FifteenBit
    , clockShift = 0
    , divisor = 8
    , timerCounter = 0
    , enabled = False
    , volume = 0
    , lastShiftRegisterOutput = 0
    , envelopeStartingVolume = 0
    , envelopeAdd = False
    , envelopePeriod = 0
    , envelopeCounter = 0
    , lengthCounter = 0
    , lengthEnabled = False
    }


noiseClockTimer : Int -> NoiseChannel -> NoiseChannel
noiseClockTimer cycles channel =
    let
        period =
            Bitwise.shiftLeftBy channel.clockShift channel.divisor

        steps =
            timerSteps period (channel.timerCounter - cycles)

        timerCounter =
            channel.timerCounter - cycles + steps * period

        ( bits, lastShiftRegisterOutput ) =
            shiftRegisterSteps steps channel.width channel.bits channel.lastShiftRegisterOutput
    in
    setLastShiftRegisterOutputBitsTimerCounter lastShiftRegisterOutput bits timerCounter channel


noiseClockLengthCounter : NoiseChannel -> NoiseChannel
noiseClockLengthCounter channel =
    if channel.lengthEnabled && channel.lengthCounter > 0 then
        noiseSetEnabledLengthCounter (channel.lengthCounter - 1 > 0) (channel.lengthCounter - 1) channel

    else
        channel


noiseClockVolumeEnvelope : NoiseChannel -> NoiseChannel
noiseClockVolumeEnvelope channel =
    let
        triggered =
            channel.envelopeCounter - 1 <= 0

        envelopeCounter =
            if not triggered then
                channel.envelopeCounter - 1

            else
                channel.envelopePeriod

        volume =
            if triggered && envelopeCounter /= 0 then
                if channel.envelopeAdd && channel.volume < noiseMaxVolume then
                    channel.volume + 1

                else if not channel.envelopeAdd && channel.volume > noiseMinVolume then
                    channel.volume - 1

                else
                    channel.volume

            else
                channel.volume
    in
    noiseSetVolumeEnvelopeCounter volume envelopeCounter channel


noiseSample : NoiseChannel -> Float
noiseSample channel =
    if channel.enabled then
        (toFloat channel.volume * noiseVolumeConversionFactor) * channel.lastShiftRegisterOutput

    else
        silence


noiseReset : NoiseChannel -> NoiseChannel
noiseReset _ =
    noiseInit


noiseWriteNRx1 : Int -> NoiseChannel -> NoiseChannel
noiseWriteNRx1 value channel =
    let
        length =
            64 - Bitwise.and 0x3F value
    in
    setLengthCounter length channel


noiseWriteNRx2 : Int -> NoiseChannel -> NoiseChannel
noiseWriteNRx2 value channel =
    let
        envelopeStartingVolume =
            Bitwise.shiftRightZfBy 4 value

        envelopeAdd =
            Bitwise.and bit3Mask value == bit3Mask

        envelopePeriod =
            Bitwise.and 0x07 value

        enabled =
            if Bitwise.and 0xF8 value == 0x00 then
                False

            else
                channel.enabled
    in
    { bits = channel.bits
    , width = channel.width
    , clockShift = channel.clockShift
    , divisor = channel.divisor
    , timerCounter = channel.timerCounter
    , volume = volumeAfterEnvelopeWrite channel.envelopeAdd channel.envelopePeriod envelopeAdd channel.volume
    , lastShiftRegisterOutput = channel.lastShiftRegisterOutput
    , enabled = enabled
    , envelopeStartingVolume = envelopeStartingVolume
    , envelopeAdd = envelopeAdd
    , envelopePeriod = envelopePeriod
    , envelopeCounter = channel.envelopeCounter
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }


noiseWriteNRx3 : Int -> NoiseChannel -> NoiseChannel
noiseWriteNRx3 value channel =
    let
        clockShift =
            Bitwise.shiftRightZfBy 4 value

        divisor =
            case Bitwise.and 0x07 value of
                0 ->
                    8

                1 ->
                    16

                2 ->
                    32

                3 ->
                    48

                4 ->
                    64

                5 ->
                    80

                6 ->
                    96

                _ ->
                    112

        widthMode =
            if Bitwise.and bit3Mask value == bit3Mask then
                SevenBit

            else
                FifteenBit
    in
    setClockShiftDivisorWidth clockShift divisor widthMode channel


noiseWriteNRx4 : Int -> NoiseChannel -> NoiseChannel
noiseWriteNRx4 value channel =
    let
        trigger =
            Bitwise.and bit7Mask value == bit7Mask

        lengthEnabled =
            Bitwise.and bit6Mask value == bit6Mask
    in
    if trigger then
        { bits = 0x7FFF
        , width = channel.width
        , clockShift = channel.clockShift
        , divisor = channel.divisor
        , timerCounter = Bitwise.shiftLeftBy channel.clockShift channel.divisor
        , volume = channel.envelopeStartingVolume
        , lastShiftRegisterOutput = channel.lastShiftRegisterOutput
        , enabled = noiseDacEnabled channel.envelopeStartingVolume channel.envelopeAdd
        , envelopeStartingVolume = channel.envelopeStartingVolume
        , envelopeAdd = channel.envelopeAdd
        , envelopePeriod = channel.envelopePeriod
        , envelopeCounter = channel.envelopePeriod
        , lengthCounter =
            if channel.lengthCounter == 0 then
                64

            else
                channel.lengthCounter
        , lengthEnabled = lengthEnabled
        }

    else
        setLengthEnabled lengthEnabled channel


noiseReadNRx1 : NoiseChannel -> Int
noiseReadNRx1 _ =
    -- This is intentional, register always reads as 0xFF!
    0xFF


noiseReadNRx2 : NoiseChannel -> Int
noiseReadNRx2 channel =
    channel.envelopeStartingVolume
        |> Bitwise.shiftLeftBy 1
        |> Bitwise.or (boolToBit channel.envelopeAdd)
        |> Bitwise.shiftLeftBy 3
        |> Bitwise.or channel.envelopePeriod


noiseReadNRx3 : NoiseChannel -> Int
noiseReadNRx3 channel =
    let
        widthModeBit =
            case channel.width of
                FifteenBit ->
                    0

                SevenBit ->
                    1

        divisorCode =
            case channel.divisor of
                8 ->
                    0

                16 ->
                    1

                32 ->
                    2

                48 ->
                    3

                64 ->
                    4

                80 ->
                    5

                96 ->
                    6

                _ ->
                    7
    in
    channel.clockShift
        |> Bitwise.shiftLeftBy 1
        |> Bitwise.or widthModeBit
        |> Bitwise.shiftLeftBy 3
        |> Bitwise.or divisorCode


noiseReadNRx4 : NoiseChannel -> Int
noiseReadNRx4 channel =
    boolToBit channel.lengthEnabled
        |> Bitwise.shiftLeftBy 6
        |> Bitwise.or 0xBF



-- Internal


noiseDacEnabled : Int -> Bool -> Bool
noiseDacEnabled envelopeStartingVolume envelopeAdd =
    envelopeStartingVolume /= 0x00 || envelopeAdd


shiftRegisterSteps : Int -> WidthMode -> Int -> Float -> ( Int, Float )
shiftRegisterSteps steps widthMode bits output =
    if steps <= 0 then
        ( bits, output )

    else
        let
            ( nextBits, nextOutput ) =
                shiftRegister bits widthMode
        in
        shiftRegisterSteps (steps - 1) widthMode nextBits nextOutput


shiftRegister : Int -> WidthMode -> ( Int, Float )
shiftRegister bits widthMode =
    let
        bit0 =
            Bitwise.and 0x01 bits

        bit1 =
            bits |> Bitwise.shiftRightZfBy 1 |> Bitwise.and 0x01

        newHighBit =
            Bitwise.xor bit0 bit1

        updatedBits =
            case widthMode of
                FifteenBit ->
                    bits
                        |> Bitwise.shiftRightZfBy 1
                        |> Bitwise.or (Bitwise.shiftLeftBy 14 newHighBit)

                SevenBit ->
                    bits
                        |> Bitwise.shiftRightZfBy 1
                        |> Bitwise.and 0x3FBF
                        |> Bitwise.or (Bitwise.shiftLeftBy 14 newHighBit)
                        |> Bitwise.or (Bitwise.shiftLeftBy 6 newHighBit)

        generatedSample =
            if bit0 == 0x01 then
                -1

            else
                1
    in
    ( updatedBits, generatedSample )


noiseMinVolume : Int
noiseMinVolume =
    0


noiseMaxVolume : Int
noiseMaxVolume =
    15


noiseVolumeConversionFactor : Float
noiseVolumeConversionFactor =
    1 / toFloat noiseMaxVolume



-- Perf


setLengthEnabled : Bool -> NoiseChannel -> NoiseChannel
setLengthEnabled lengthEnabled channel =
    { bits = channel.bits
    , width = channel.width
    , clockShift = channel.clockShift
    , divisor = channel.divisor
    , timerCounter = channel.timerCounter
    , volume = channel.volume
    , lastShiftRegisterOutput = channel.lastShiftRegisterOutput
    , enabled = channel.enabled
    , envelopeStartingVolume = channel.envelopeStartingVolume
    , envelopeAdd = channel.envelopeAdd
    , envelopePeriod = channel.envelopePeriod
    , envelopeCounter = channel.envelopeCounter
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = lengthEnabled
    }


setClockShiftDivisorWidth : Int -> Int -> WidthMode -> NoiseChannel -> NoiseChannel
setClockShiftDivisorWidth clockShift divisor width channel =
    { bits = channel.bits
    , width = width
    , clockShift = clockShift
    , divisor = divisor
    , timerCounter = channel.timerCounter
    , volume = channel.volume
    , lastShiftRegisterOutput = channel.lastShiftRegisterOutput
    , enabled = channel.enabled
    , envelopeStartingVolume = channel.envelopeStartingVolume
    , envelopeAdd = channel.envelopeAdd
    , envelopePeriod = channel.envelopePeriod
    , envelopeCounter = channel.envelopeCounter
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }


setLengthCounter : Int -> NoiseChannel -> NoiseChannel
setLengthCounter lengthCounter channel =
    { bits = channel.bits
    , width = channel.width
    , clockShift = channel.clockShift
    , divisor = channel.divisor
    , timerCounter = channel.timerCounter
    , volume = channel.volume
    , lastShiftRegisterOutput = channel.lastShiftRegisterOutput
    , enabled = channel.enabled
    , envelopeStartingVolume = channel.envelopeStartingVolume
    , envelopeAdd = channel.envelopeAdd
    , envelopePeriod = channel.envelopePeriod
    , envelopeCounter = channel.envelopeCounter
    , lengthCounter = lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }


noiseSetEnabledLengthCounter : Bool -> Int -> NoiseChannel -> NoiseChannel
noiseSetEnabledLengthCounter enabled lengthCounter channel =
    { bits = channel.bits
    , width = channel.width
    , clockShift = channel.clockShift
    , divisor = channel.divisor
    , timerCounter = channel.timerCounter
    , volume = channel.volume
    , lastShiftRegisterOutput = channel.lastShiftRegisterOutput
    , enabled = enabled
    , envelopeStartingVolume = channel.envelopeStartingVolume
    , envelopeAdd = channel.envelopeAdd
    , envelopePeriod = channel.envelopePeriod
    , envelopeCounter = channel.envelopeCounter
    , lengthCounter = lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }


setLastShiftRegisterOutputBitsTimerCounter : Float -> Int -> Int -> NoiseChannel -> NoiseChannel
setLastShiftRegisterOutputBitsTimerCounter lastShiftRegisterOutput bits timerCounter channel =
    { bits = bits
    , width = channel.width
    , clockShift = channel.clockShift
    , divisor = channel.divisor
    , timerCounter = timerCounter
    , volume = channel.volume
    , lastShiftRegisterOutput = lastShiftRegisterOutput
    , enabled = channel.enabled
    , envelopeStartingVolume = channel.envelopeStartingVolume
    , envelopeAdd = channel.envelopeAdd
    , envelopePeriod = channel.envelopePeriod
    , envelopeCounter = channel.envelopeCounter
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }


noiseSetVolumeEnvelopeCounter : Int -> Int -> NoiseChannel -> NoiseChannel
noiseSetVolumeEnvelopeCounter volume envelopeCounter channel =
    { bits = channel.bits
    , width = channel.width
    , clockShift = channel.clockShift
    , divisor = channel.divisor
    , timerCounter = channel.timerCounter
    , volume = volume
    , lastShiftRegisterOutput = channel.lastShiftRegisterOutput
    , enabled = channel.enabled
    , envelopeStartingVolume = channel.envelopeStartingVolume
    , envelopeAdd = channel.envelopeAdd
    , envelopePeriod = channel.envelopePeriod
    , envelopeCounter = envelopeCounter
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }



-- APU DUTYCYCLE


type DutyCycle
    = DutyZero
    | DutyOne
    | DutyTwo
    | DutyThree


dutyCycleSample : DutyCycle -> Int -> Float
dutyCycleSample duty index =
    let
        normalizedIndex =
            remainderBy 8 index
    in
    case duty of
        DutyZero ->
            case normalizedIndex of
                0 ->
                    -1

                1 ->
                    -1

                2 ->
                    -1

                3 ->
                    -1

                4 ->
                    -1

                5 ->
                    -1

                6 ->
                    -1

                _ ->
                    1

        DutyOne ->
            case normalizedIndex of
                0 ->
                    1

                1 ->
                    -1

                2 ->
                    -1

                3 ->
                    -1

                4 ->
                    -1

                5 ->
                    -1

                6 ->
                    -1

                _ ->
                    1

        DutyTwo ->
            case normalizedIndex of
                0 ->
                    1

                1 ->
                    -1

                2 ->
                    -1

                3 ->
                    -1

                4 ->
                    -1

                5 ->
                    1

                6 ->
                    1

                _ ->
                    1

        DutyThree ->
            case normalizedIndex of
                0 ->
                    -1

                1 ->
                    1

                2 ->
                    1

                3 ->
                    1

                4 ->
                    1

                5 ->
                    1

                6 ->
                    1

                _ ->
                    -1



-- APU PULSECHANNEL


type alias PulseChannel =
    { dutyCycle : DutyCycle
    , wavePosition : Int
    , volume : Int
    , enabled : Bool
    , frequency : Int
    , timerValue : Int

    -- Frequency Sweep
    , sweepPeriod : Int
    , sweepNegate : Bool
    , sweepShift : Int
    , sweepShadowFrequency : Int
    , sweepCounter : Int
    , sweepEnabled : Bool

    -- Volume Envelope
    , envelopeStartingVolume : Int
    , envelopeAdd : Bool
    , envelopePeriod : Int
    , envelopeCounter : Int

    -- Length
    , lengthCounter : Int
    , lengthEnabled : Bool
    }


pulseInit : PulseChannel
pulseInit =
    { dutyCycle = DutyZero
    , wavePosition = 0
    , volume = 0
    , enabled = False
    , frequency = 0
    , sweepPeriod = 0
    , sweepNegate = False
    , sweepShift = 0
    , envelopeStartingVolume = 0
    , envelopeAdd = False
    , envelopePeriod = 0
    , envelopeCounter = 0
    , timerValue = 0
    , sweepShadowFrequency = 0
    , sweepCounter = 0
    , sweepEnabled = False
    , lengthCounter = 0
    , lengthEnabled = False
    }


pulseClockTimer : Int -> PulseChannel -> PulseChannel
pulseClockTimer cycles channel =
    let
        period =
            (2048 - channel.frequency) * 4

        steps =
            timerSteps period (channel.timerValue - cycles)

        timerValue =
            channel.timerValue - cycles + steps * period

        wavePosition =
            remainderBy 8 (channel.wavePosition + steps)
    in
    { dutyCycle = channel.dutyCycle
    , wavePosition = wavePosition
    , volume = channel.volume
    , enabled = channel.enabled
    , frequency = channel.frequency
    , sweepPeriod = channel.sweepPeriod
    , sweepNegate = channel.sweepNegate
    , sweepShift = channel.sweepShift
    , envelopeStartingVolume = channel.envelopeStartingVolume
    , envelopeAdd = channel.envelopeAdd
    , envelopePeriod = channel.envelopePeriod
    , envelopeCounter = channel.envelopeCounter
    , timerValue = timerValue
    , sweepShadowFrequency = channel.sweepShadowFrequency
    , sweepCounter = channel.sweepCounter
    , sweepEnabled = channel.sweepEnabled
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }


pulseClockLengthCounter : PulseChannel -> PulseChannel
pulseClockLengthCounter channel =
    if channel.lengthEnabled && channel.lengthCounter > 0 then
        pulseSetEnabledLengthCounter (channel.lengthCounter - 1 > 0) (channel.lengthCounter - 1) channel

    else
        channel


clockSweepUnit : PulseChannel -> PulseChannel
clockSweepUnit channel =
    let
        triggered =
            channel.sweepCounter - 1 <= 0

        sweepCounter =
            if triggered then
                channel.sweepPeriod

            else
                channel.sweepCounter - 1
    in
    if triggered && channel.sweepEnabled && channel.sweepPeriod /= 0 then
        let
            calculatedFrequency =
                frequencyCalculation channel.sweepShadowFrequency channel.sweepShift channel.sweepNegate
        in
        if calculatedFrequency <= 2047 && channel.sweepShift /= 0 then
            { dutyCycle = channel.dutyCycle
            , wavePosition = channel.wavePosition
            , volume = channel.volume
            , enabled =
                channel.enabled
                    && frequencyCalculation calculatedFrequency channel.sweepShift channel.sweepNegate
                    <= 2047
            , frequency = calculatedFrequency
            , sweepPeriod = channel.sweepPeriod
            , sweepNegate = channel.sweepNegate
            , sweepShift = channel.sweepShift
            , envelopeStartingVolume = channel.envelopeStartingVolume
            , envelopeAdd = channel.envelopeAdd
            , envelopePeriod = channel.envelopePeriod
            , envelopeCounter = channel.envelopeCounter
            , timerValue = channel.timerValue
            , sweepShadowFrequency = calculatedFrequency
            , sweepCounter = sweepCounter
            , sweepEnabled = channel.sweepEnabled
            , lengthCounter = channel.lengthCounter
            , lengthEnabled = channel.lengthEnabled
            }

        else
            setEnabledSweepCounter (channel.enabled && calculatedFrequency <= 2047) sweepCounter channel

    else
        setSweepCounter sweepCounter channel


pulseClockVolumeEnvelope : PulseChannel -> PulseChannel
pulseClockVolumeEnvelope channel =
    let
        triggered =
            channel.envelopeCounter - 1 <= 0

        envelopeCounter =
            if not triggered then
                channel.envelopeCounter - 1

            else
                channel.envelopePeriod

        volume =
            if triggered && envelopeCounter /= 0 then
                if channel.envelopeAdd && channel.volume < pulseMaxVolume then
                    channel.volume + 1

                else if not channel.envelopeAdd && channel.volume > pulseMinVolume then
                    channel.volume - 1

                else
                    channel.volume

            else
                channel.volume
    in
    pulseSetVolumeEnvelopeCounter volume envelopeCounter channel


pulseSample : PulseChannel -> Float
pulseSample { enabled, dutyCycle, wavePosition, volume } =
    if enabled then
        (toFloat volume * pulseVolumeConversionFactor) * dutyCycleSample dutyCycle wavePosition

    else
        silence


pulseReset : PulseChannel -> PulseChannel
pulseReset _ =
    pulseInit


pulseWriteNRx0 : Int -> PulseChannel -> PulseChannel
pulseWriteNRx0 value channel =
    let
        sweepPeriod =
            Bitwise.and 0x07 (Bitwise.shiftRightZfBy 4 value)

        sweepNegate =
            Bitwise.and bit3Mask value == bit3Mask

        sweepShift =
            Bitwise.and 0x07 value
    in
    setSweepPeriodNegateShift sweepPeriod sweepNegate sweepShift channel


pulseWriteNRx1 : Int -> PulseChannel -> PulseChannel
pulseWriteNRx1 value channel =
    let
        dutyCycle =
            case Bitwise.shiftRightZfBy 6 value of
                0x00 ->
                    DutyZero

                0x01 ->
                    DutyOne

                0x02 ->
                    DutyTwo

                _ ->
                    DutyThree

        length =
            64 - Bitwise.and 0x3F value
    in
    setDutyCycleLengthCounter dutyCycle length channel


pulseWriteNRx2 : Int -> PulseChannel -> PulseChannel
pulseWriteNRx2 value channel =
    let
        envelopeStartingVolume =
            Bitwise.shiftRightZfBy 4 value

        envelopeAdd =
            Bitwise.and bit3Mask value == bit3Mask

        envelopePeriod =
            Bitwise.and 0x07 value

        enabled =
            if Bitwise.and 0xF8 value == 0x00 then
                False

            else
                channel.enabled
    in
    { dutyCycle = channel.dutyCycle
    , wavePosition = channel.wavePosition
    , volume = volumeAfterEnvelopeWrite channel.envelopeAdd channel.envelopePeriod envelopeAdd channel.volume
    , enabled = enabled
    , frequency = channel.frequency
    , sweepPeriod = channel.sweepPeriod
    , sweepNegate = channel.sweepNegate
    , sweepShift = channel.sweepShift
    , envelopeStartingVolume = envelopeStartingVolume
    , envelopeAdd = envelopeAdd
    , envelopePeriod = envelopePeriod
    , envelopeCounter = channel.envelopeCounter
    , timerValue = channel.timerValue
    , sweepShadowFrequency = channel.sweepShadowFrequency
    , sweepCounter = channel.sweepCounter
    , sweepEnabled = channel.sweepEnabled
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }


pulseWriteNRx3 : Int -> PulseChannel -> PulseChannel
pulseWriteNRx3 value channel =
    let
        frequency =
            Bitwise.or (Bitwise.and 0x0700 channel.frequency) value
    in
    pulseSetFrequency frequency channel


pulseWriteNRx4 : Int -> PulseChannel -> PulseChannel
pulseWriteNRx4 value channel =
    let
        trigger =
            Bitwise.and bit7Mask value == bit7Mask

        lengthEnabled =
            Bitwise.and bit6Mask value == bit6Mask

        frequency =
            value
                |> Bitwise.and 0x07
                |> Bitwise.shiftLeftBy 8
                |> Bitwise.or (Bitwise.and 0xFF channel.frequency)
    in
    if trigger then
        { dutyCycle = channel.dutyCycle
        , wavePosition = 0
        , volume = channel.envelopeStartingVolume
        , enabled =
            pulseDacEnabled channel.envelopeStartingVolume channel.envelopeAdd
                && (channel.sweepShift
                        == 0
                        || frequencyCalculation frequency channel.sweepShift channel.sweepNegate
                        <= 2047
                   )
        , frequency = frequency
        , sweepPeriod = channel.sweepPeriod
        , sweepNegate = channel.sweepNegate
        , sweepShift = channel.sweepShift
        , envelopeStartingVolume = channel.envelopeStartingVolume
        , envelopeAdd = channel.envelopeAdd
        , envelopePeriod = channel.envelopePeriod
        , envelopeCounter = channel.envelopePeriod
        , timerValue = (2048 - frequency) * 4
        , sweepShadowFrequency = frequency
        , sweepCounter = channel.sweepPeriod
        , sweepEnabled = channel.sweepPeriod /= 0 || channel.sweepShift /= 0
        , lengthCounter =
            if channel.lengthCounter == 0 then
                64

            else
                channel.lengthCounter
        , lengthEnabled = lengthEnabled
        }

    else
        pulseSetFrequencyLengthEnabled frequency lengthEnabled channel


pulseReadNRx0 : PulseChannel -> Int
pulseReadNRx0 channel =
    0x01
        |> Bitwise.shiftLeftBy 3
        |> Bitwise.or channel.sweepPeriod
        |> Bitwise.shiftLeftBy 1
        |> Bitwise.or (boolToBit channel.sweepNegate)
        |> Bitwise.shiftLeftBy 3
        |> Bitwise.or channel.sweepShift


pulseReadNRx1 : PulseChannel -> Int
pulseReadNRx1 channel =
    let
        dutyBits =
            case channel.dutyCycle of
                DutyZero ->
                    0x00

                DutyOne ->
                    0x01

                DutyTwo ->
                    0x02

                DutyThree ->
                    0x03
    in
    dutyBits
        |> Bitwise.shiftLeftBy 6
        |> Bitwise.or 0x3F


pulseReadNRx2 : PulseChannel -> Int
pulseReadNRx2 channel =
    channel.envelopeStartingVolume
        |> Bitwise.shiftLeftBy 1
        |> Bitwise.or (boolToBit channel.envelopeAdd)
        |> Bitwise.shiftLeftBy 3
        |> Bitwise.or channel.envelopePeriod


pulseReadNRx3 : PulseChannel -> Int
pulseReadNRx3 _ =
    -- This is intentional, register always reads as 0xFF!
    0xFF


pulseReadNRx4 : PulseChannel -> Int
pulseReadNRx4 channel =
    boolToBit channel.lengthEnabled
        |> Bitwise.shiftLeftBy 6
        |> Bitwise.or 0xBF



-- Internal


frequencyCalculation : Int -> Int -> Bool -> Int
frequencyCalculation shadowFrequency shift negate =
    let
        shiftedShadowFrequency =
            Bitwise.shiftRightZfBy shift shadowFrequency
    in
    if negate then
        shadowFrequency - shiftedShadowFrequency

    else
        shadowFrequency + shiftedShadowFrequency


pulseDacEnabled : Int -> Bool -> Bool
pulseDacEnabled envelopeStartingVolume envelopeAdd =
    envelopeStartingVolume /= 0x00 || envelopeAdd


pulseMinVolume : Int
pulseMinVolume =
    0


pulseMaxVolume : Int
pulseMaxVolume =
    15


pulseVolumeConversionFactor : Float
pulseVolumeConversionFactor =
    1 / toFloat pulseMaxVolume



-- Internal performance setters


pulseSetFrequencyLengthEnabled : Int -> Bool -> PulseChannel -> PulseChannel
pulseSetFrequencyLengthEnabled frequency lengthEnabled channel =
    { dutyCycle = channel.dutyCycle
    , wavePosition = channel.wavePosition
    , volume = channel.volume
    , enabled = channel.enabled
    , frequency = frequency
    , sweepPeriod = channel.sweepPeriod
    , sweepNegate = channel.sweepNegate
    , sweepShift = channel.sweepShift
    , envelopeStartingVolume = channel.envelopeStartingVolume
    , envelopeAdd = channel.envelopeAdd
    , envelopePeriod = channel.envelopePeriod
    , envelopeCounter = channel.envelopeCounter
    , timerValue = channel.timerValue
    , sweepShadowFrequency = channel.sweepShadowFrequency
    , sweepCounter = channel.sweepCounter
    , sweepEnabled = channel.sweepEnabled
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = lengthEnabled
    }


pulseSetFrequency : Int -> PulseChannel -> PulseChannel
pulseSetFrequency frequency channel =
    { dutyCycle = channel.dutyCycle
    , wavePosition = channel.wavePosition
    , volume = channel.volume
    , enabled = channel.enabled
    , frequency = frequency
    , sweepPeriod = channel.sweepPeriod
    , sweepNegate = channel.sweepNegate
    , sweepShift = channel.sweepShift
    , envelopeStartingVolume = channel.envelopeStartingVolume
    , envelopeAdd = channel.envelopeAdd
    , envelopePeriod = channel.envelopePeriod
    , envelopeCounter = channel.envelopeCounter
    , timerValue = channel.timerValue
    , sweepShadowFrequency = channel.sweepShadowFrequency
    , sweepCounter = channel.sweepCounter
    , sweepEnabled = channel.sweepEnabled
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }


setDutyCycleLengthCounter : DutyCycle -> Int -> PulseChannel -> PulseChannel
setDutyCycleLengthCounter dutyCycle length channel =
    { dutyCycle = dutyCycle
    , wavePosition = channel.wavePosition
    , volume = channel.volume
    , enabled = channel.enabled
    , frequency = channel.frequency
    , sweepPeriod = channel.sweepPeriod
    , sweepNegate = channel.sweepNegate
    , sweepShift = channel.sweepShift
    , envelopeStartingVolume = channel.envelopeStartingVolume
    , envelopeAdd = channel.envelopeAdd
    , envelopePeriod = channel.envelopePeriod
    , envelopeCounter = channel.envelopeCounter
    , timerValue = channel.timerValue
    , sweepShadowFrequency = channel.sweepShadowFrequency
    , sweepCounter = channel.sweepCounter
    , sweepEnabled = channel.sweepEnabled
    , lengthCounter = length
    , lengthEnabled = channel.lengthEnabled
    }


setSweepPeriodNegateShift : Int -> Bool -> Int -> PulseChannel -> PulseChannel
setSweepPeriodNegateShift sweepPeriod sweepNegate sweepShift channel =
    { dutyCycle = channel.dutyCycle
    , wavePosition = channel.wavePosition
    , volume = channel.volume
    , enabled = channel.enabled
    , frequency = channel.frequency
    , sweepPeriod = sweepPeriod
    , sweepNegate = sweepNegate
    , sweepShift = sweepShift
    , envelopeStartingVolume = channel.envelopeStartingVolume
    , envelopeAdd = channel.envelopeAdd
    , envelopePeriod = channel.envelopePeriod
    , envelopeCounter = channel.envelopeCounter
    , timerValue = channel.timerValue
    , sweepShadowFrequency = channel.sweepShadowFrequency
    , sweepCounter = channel.sweepCounter
    , sweepEnabled = channel.sweepEnabled
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }


pulseSetEnabledLengthCounter : Bool -> Int -> PulseChannel -> PulseChannel
pulseSetEnabledLengthCounter enabled lengthCounter channel =
    { dutyCycle = channel.dutyCycle
    , wavePosition = channel.wavePosition
    , volume = channel.volume
    , enabled = enabled
    , frequency = channel.frequency
    , sweepPeriod = channel.sweepPeriod
    , sweepNegate = channel.sweepNegate
    , sweepShift = channel.sweepShift
    , envelopeStartingVolume = channel.envelopeStartingVolume
    , envelopeAdd = channel.envelopeAdd
    , envelopePeriod = channel.envelopePeriod
    , envelopeCounter = channel.envelopeCounter
    , timerValue = channel.timerValue
    , sweepShadowFrequency = channel.sweepShadowFrequency
    , sweepCounter = channel.sweepCounter
    , sweepEnabled = channel.sweepEnabled
    , lengthCounter = lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }


setEnabledSweepCounter : Bool -> Int -> PulseChannel -> PulseChannel
setEnabledSweepCounter enabled sweepCounter channel =
    { dutyCycle = channel.dutyCycle
    , wavePosition = channel.wavePosition
    , volume = channel.volume
    , enabled = enabled
    , frequency = channel.frequency
    , sweepPeriod = channel.sweepPeriod
    , sweepNegate = channel.sweepNegate
    , sweepShift = channel.sweepShift
    , envelopeStartingVolume = channel.envelopeStartingVolume
    , envelopeAdd = channel.envelopeAdd
    , envelopePeriod = channel.envelopePeriod
    , envelopeCounter = channel.envelopeCounter
    , timerValue = channel.timerValue
    , sweepShadowFrequency = channel.sweepShadowFrequency
    , sweepCounter = sweepCounter
    , sweepEnabled = channel.sweepEnabled
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }


setSweepCounter : Int -> PulseChannel -> PulseChannel
setSweepCounter sweepCounter channel =
    { dutyCycle = channel.dutyCycle
    , wavePosition = channel.wavePosition
    , volume = channel.volume
    , enabled = channel.enabled
    , frequency = channel.frequency
    , sweepPeriod = channel.sweepPeriod
    , sweepNegate = channel.sweepNegate
    , sweepShift = channel.sweepShift
    , envelopeStartingVolume = channel.envelopeStartingVolume
    , envelopeAdd = channel.envelopeAdd
    , envelopePeriod = channel.envelopePeriod
    , envelopeCounter = channel.envelopeCounter
    , timerValue = channel.timerValue
    , sweepShadowFrequency = channel.sweepShadowFrequency
    , sweepCounter = sweepCounter
    , sweepEnabled = channel.sweepEnabled
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }


pulseSetVolumeEnvelopeCounter : Int -> Int -> PulseChannel -> PulseChannel
pulseSetVolumeEnvelopeCounter volume envelopeCounter channel =
    { dutyCycle = channel.dutyCycle
    , wavePosition = channel.wavePosition
    , volume = volume
    , enabled = channel.enabled
    , frequency = channel.frequency
    , sweepPeriod = channel.sweepPeriod
    , sweepNegate = channel.sweepNegate
    , sweepShift = channel.sweepShift
    , envelopeStartingVolume = channel.envelopeStartingVolume
    , envelopeAdd = channel.envelopeAdd
    , envelopePeriod = channel.envelopePeriod
    , envelopeCounter = envelopeCounter
    , timerValue = channel.timerValue
    , sweepShadowFrequency = channel.sweepShadowFrequency
    , sweepCounter = channel.sweepCounter
    , sweepEnabled = channel.sweepEnabled
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }



-- APU WAVECHANNEL


type alias WaveChannel =
    { waveRam : RAM
    , frequency : Int
    , wavePosition : Int
    , timerValue : Int
    , dacPower : Bool
    , enabled : Bool
    , volume : Int

    -- Length
    , lengthCounter : Int
    , lengthEnabled : Bool
    }


waveInit : WaveChannel
waveInit =
    { waveRam = ramInit sampleCount
    , frequency = 0
    , wavePosition = 0
    , timerValue = 0
    , dacPower = False
    , enabled = False
    , volume = 0
    , lengthCounter = 0
    , lengthEnabled = False
    }


waveClockTimer : Int -> WaveChannel -> WaveChannel
waveClockTimer cycles channel =
    let
        period =
            (2048 - channel.frequency) * 2

        steps =
            timerSteps period (channel.timerValue - cycles)

        timerValue =
            channel.timerValue - cycles + steps * period

        wavePosition =
            remainderBy sampleCount (channel.wavePosition + steps)
    in
    setWavePositionTimerValue wavePosition timerValue channel


waveClockLengthCounter : WaveChannel -> WaveChannel
waveClockLengthCounter channel =
    if channel.lengthEnabled && channel.lengthCounter > 0 then
        waveSetEnabledLengthCounter (channel.lengthCounter - 1 > 0) (channel.lengthCounter - 1) channel

    else
        channel


waveSample : WaveChannel -> Float
waveSample channel =
    if channel.enabled && channel.dacPower then
        (toFloat channel.volume * (1 / 16)) * sampleFromWaveRam channel.wavePosition channel.waveRam

    else
        silence


waveReset : WaveChannel -> WaveChannel
waveReset channel =
    setWaveRam channel.waveRam waveInit


waveWriteNRx0 : Int -> WaveChannel -> WaveChannel
waveWriteNRx0 value channel =
    let
        dacPower =
            Bitwise.and bit7Mask value == bit7Mask

        enabled =
            if not dacPower then
                False

            else
                channel.enabled
    in
    { waveRam = channel.waveRam
    , frequency = channel.frequency
    , wavePosition = channel.wavePosition
    , timerValue = channel.timerValue
    , dacPower = dacPower
    , enabled = enabled
    , volume = channel.volume
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }


waveWriteNRx1 : Int -> WaveChannel -> WaveChannel
waveWriteNRx1 value channel =
    { waveRam = channel.waveRam
    , frequency = channel.frequency
    , wavePosition = channel.wavePosition
    , timerValue = channel.timerValue
    , dacPower = channel.dacPower
    , enabled = channel.enabled
    , volume = channel.volume
    , lengthCounter = 256 - value
    , lengthEnabled = channel.lengthEnabled
    }


waveWriteNRx2 : Int -> WaveChannel -> WaveChannel
waveWriteNRx2 value channel =
    let
        volume =
            case value |> Bitwise.shiftRightZfBy 5 |> Bitwise.and 0x03 of
                0x00 ->
                    0

                0x01 ->
                    waveMaxVolume

                0x02 ->
                    waveMaxVolume // 2

                _ ->
                    waveMaxVolume // 4
    in
    setVolume volume channel


waveWriteNRx3 : Int -> WaveChannel -> WaveChannel
waveWriteNRx3 value channel =
    let
        frequency =
            Bitwise.or (Bitwise.and 0x0700 channel.frequency) value
    in
    waveSetFrequency frequency channel


waveWriteNRx4 : Int -> WaveChannel -> WaveChannel
waveWriteNRx4 value channel =
    let
        trigger =
            Bitwise.and bit7Mask value == bit7Mask

        lengthEnabled =
            Bitwise.and bit6Mask value == bit6Mask

        frequency =
            value
                |> Bitwise.and 0x07
                |> Bitwise.shiftLeftBy 8
                |> Bitwise.or (Bitwise.and 0xFF channel.frequency)
    in
    if trigger then
        { waveRam = channel.waveRam
        , frequency = frequency
        , wavePosition = 0
        , timerValue = (2048 - frequency) * 2
        , dacPower = channel.dacPower
        , enabled = channel.dacPower
        , volume = channel.volume
        , lengthCounter =
            if channel.lengthCounter == 0 then
                256

            else
                channel.lengthCounter
        , lengthEnabled = lengthEnabled
        }

    else
        waveSetFrequencyLengthEnabled frequency lengthEnabled channel


waveWriteWaveRam : Int -> Int -> WaveChannel -> WaveChannel
waveWriteWaveRam address value channel =
    setWaveRam (ramWriteWord8 address value channel.waveRam) channel


waveReadNRx0 : WaveChannel -> Int
waveReadNRx0 channel =
    channel.dacPower
        |> boolToBit
        |> Bitwise.shiftLeftBy 7
        |> Bitwise.or 0x7F


waveReadNRx1 : WaveChannel -> Int
waveReadNRx1 _ =
    -- This is intentional, register always reads as 0xFF!
    0xFF


waveReadNRx2 : WaveChannel -> Int
waveReadNRx2 channel =
    let
        volumeCode =
            if channel.volume == 0 then
                0x00

            else if channel.volume == waveMaxVolume then
                0x01

            else if channel.volume == (waveMaxVolume // 2) then
                0x02

            else
                0x03
    in
    volumeCode
        |> Bitwise.shiftLeftBy 5
        |> Bitwise.or 0x9F


waveReadNRx3 : WaveChannel -> Int
waveReadNRx3 _ =
    -- This is intentional, register always reads as 0xFF!
    0xFF


waveReadNRx4 : WaveChannel -> Int
waveReadNRx4 channel =
    boolToBit channel.lengthEnabled
        |> Bitwise.shiftLeftBy 6
        |> Bitwise.or 0xBF


waveReadWaveRam : Int -> WaveChannel -> Int
waveReadWaveRam address channel =
    ramReadWord8 channel.waveRam address



-- Internal


sampleFromWaveRam : Int -> RAM -> Float
sampleFromWaveRam index ram =
    let
        sanitizedIndex =
            remainderBy sampleCount index

        byte =
            ramReadWord8 ram (sanitizedIndex // 2)

        rawSample =
            if remainderBy 2 sanitizedIndex == 0 then
                Bitwise.shiftRightZfBy 4 byte

            else
                Bitwise.and 0x0F byte
    in
    toFloat rawSample * (2 / 15) - 1


sampleCount : Int
sampleCount =
    32


waveMaxVolume : Int
waveMaxVolume =
    16



-- Perf


waveSetEnabledLengthCounter : Bool -> Int -> WaveChannel -> WaveChannel
waveSetEnabledLengthCounter enabled lengthCounter channel =
    { waveRam = channel.waveRam
    , frequency = channel.frequency
    , wavePosition = channel.wavePosition
    , timerValue = channel.timerValue
    , dacPower = channel.dacPower
    , enabled = enabled
    , volume = channel.volume
    , lengthCounter = lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }


waveSetFrequencyLengthEnabled : Int -> Bool -> WaveChannel -> WaveChannel
waveSetFrequencyLengthEnabled frequency lengthEnabled channel =
    { waveRam = channel.waveRam
    , frequency = frequency
    , wavePosition = channel.wavePosition
    , timerValue = channel.timerValue
    , dacPower = channel.dacPower
    , enabled = channel.enabled
    , volume = channel.volume
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = lengthEnabled
    }


waveSetFrequency : Int -> WaveChannel -> WaveChannel
waveSetFrequency frequency channel =
    { waveRam = channel.waveRam
    , frequency = frequency
    , wavePosition = channel.wavePosition
    , timerValue = channel.timerValue
    , dacPower = channel.dacPower
    , enabled = channel.enabled
    , volume = channel.volume
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }


setVolume : Int -> WaveChannel -> WaveChannel
setVolume volume channel =
    { waveRam = channel.waveRam
    , frequency = channel.frequency
    , wavePosition = channel.wavePosition
    , timerValue = channel.timerValue
    , dacPower = channel.dacPower
    , enabled = channel.enabled
    , volume = volume
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }


setWavePositionTimerValue : Int -> Int -> WaveChannel -> WaveChannel
setWavePositionTimerValue wavePosition timerValue channel =
    { waveRam = channel.waveRam
    , frequency = channel.frequency
    , wavePosition = wavePosition
    , timerValue = timerValue
    , dacPower = channel.dacPower
    , enabled = channel.enabled
    , volume = channel.volume
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }


setWaveRam : RAM -> WaveChannel -> WaveChannel
setWaveRam ram channel =
    { waveRam = ram
    , frequency = channel.frequency
    , wavePosition = channel.wavePosition
    , timerValue = channel.timerValue
    , dacPower = channel.dacPower
    , enabled = channel.enabled
    , volume = channel.volume
    , lengthCounter = channel.lengthCounter
    , lengthEnabled = channel.lengthEnabled
    }



-- APU


type alias APU =
    { channel1 : PulseChannel
    , channel2 : PulseChannel
    , channel3 : WaveChannel
    , channel4 : NoiseChannel
    , sampleBuffer : List ( Float, Float )
    , cycleAccumulator : Int
    , frameSequencerCounter : Int
    , frameSequence : Int
    , enabled : Bool
    , powerOn : Bool
    , leftVolume : Int
    , rightVolume : Int
    , vinLeftEnable : Bool
    , vinRightEnable : Bool
    , enabledChannels :
        { channel1Left : Bool
        , channel2Left : Bool
        , channel3Left : Bool
        , channel4Left : Bool
        , channel1Right : Bool
        , channel2Right : Bool
        , channel3Right : Bool
        , channel4Right : Bool
        }
    }


apuInit : Bool -> APU
apuInit enabled =
    { channel1 = pulseInit
    , channel2 = pulseInit
    , channel3 = waveInit
    , channel4 = noiseInit
    , sampleBuffer = []
    , cycleAccumulator = 0
    , frameSequencerCounter = 0
    , frameSequence = 0
    , enabled = enabled
    , powerOn = True
    , leftVolume = 0
    , rightVolume = 0
    , vinLeftEnable = False
    , vinRightEnable = False
    , enabledChannels =
        { channel1Left = False
        , channel2Left = False
        , channel3Left = False
        , channel4Left = False
        , channel1Right = False
        , channel2Right = False
        , channel3Right = False
        , channel4Right = False
        }
    }


apuEmulate : Int -> APU -> APU
apuEmulate cycles apu =
    if apu.enabled then
        let
            updatedCycleAccumulator =
                remainderBy cyclesPerSample (apu.cycleAccumulator + cycles)

            generateSample =
                apu.cycleAccumulator + cycles >= cyclesPerSample

            frameSequencerTriggered =
                apu.frameSequencerCounter - cycles <= 0

            frameSequencerCounter =
                if frameSequencerTriggered then
                    cyclesPerSecond // 512 + (apu.frameSequencerCounter - cycles)

                else
                    apu.frameSequencerCounter - cycles

            frameSequence =
                if frameSequencerTriggered then
                    remainderBy 8 (apu.frameSequence + 1)

                else
                    apu.frameSequence

            updatedChannel1 =
                pulseClockTimer cycles
                    (if frameSequencerTriggered then
                        pulseFrameSequencerStep frameSequence apu.channel1

                     else
                        apu.channel1
                    )

            updatedChannel2 =
                pulseClockTimer cycles
                    (if frameSequencerTriggered then
                        pulseFrameSequencerStep frameSequence apu.channel2

                     else
                        apu.channel2
                    )

            updatedChannel3 =
                waveClockTimer cycles
                    (if frameSequencerTriggered then
                        waveFrameSequencerStep frameSequence apu.channel3

                     else
                        apu.channel3
                    )

            updatedChannel4 =
                noiseClockTimer cycles
                    (if frameSequencerTriggered then
                        noiseFrameSequencerStep frameSequence apu.channel4

                     else
                        apu.channel4
                    )

            updatedSampleBuffer =
                if generateSample then
                    mixSamples updatedChannel1 updatedChannel2 updatedChannel3 updatedChannel4 apu :: apu.sampleBuffer

                else
                    apu.sampleBuffer
        in
        { sampleBuffer = updatedSampleBuffer
        , cycleAccumulator = updatedCycleAccumulator
        , channel1 = updatedChannel1
        , channel2 = updatedChannel2
        , channel3 = updatedChannel3
        , channel4 = updatedChannel4
        , frameSequencerCounter = frameSequencerCounter
        , frameSequence = frameSequence
        , enabled = apu.enabled
        , powerOn = apu.powerOn
        , leftVolume = apu.leftVolume
        , rightVolume = apu.rightVolume
        , vinLeftEnable = apu.vinLeftEnable
        , vinRightEnable = apu.vinRightEnable
        , enabledChannels = apu.enabledChannels
        }

    else
        apu


{-| Cycles until the next sample, or the frame sequencer's next step.
-}
apuCyclesToNextEvent : APU -> Int
apuCyclesToNextEvent apu =
    if apu.enabled then
        min (cyclesPerSample - apu.cycleAccumulator) apu.frameSequencerCounter

    else
        noEvent


apuDrainAudioBuffer : APU -> ( APU, List ( Float, Float ) )
apuDrainAudioBuffer apu =
    if apu.enabled then
        ( { sampleBuffer = []
          , cycleAccumulator = apu.cycleAccumulator
          , channel1 = apu.channel1
          , channel2 = apu.channel2
          , channel3 = apu.channel3
          , channel4 = apu.channel4
          , frameSequencerCounter = apu.frameSequencerCounter
          , frameSequence = apu.frameSequence
          , enabled = apu.enabled
          , powerOn = apu.powerOn
          , leftVolume = apu.leftVolume
          , rightVolume = apu.rightVolume
          , vinLeftEnable = apu.vinLeftEnable
          , vinRightEnable = apu.vinRightEnable
          , enabledChannels = apu.enabledChannels
          }
        , apu.sampleBuffer
        )

    else
        ( apu, [] )


writeNR10 : Int -> APU -> APU
writeNR10 value apu =
    setChannel1 (pulseWriteNRx0 value apu.channel1) apu


writeNR11 : Int -> APU -> APU
writeNR11 value apu =
    setChannel1 (pulseWriteNRx1 value apu.channel1) apu


writeNR12 : Int -> APU -> APU
writeNR12 value apu =
    setChannel1 (pulseWriteNRx2 value apu.channel1) apu


writeNR13 : Int -> APU -> APU
writeNR13 value apu =
    setChannel1 (pulseWriteNRx3 value apu.channel1) apu


writeNR14 : Int -> APU -> APU
writeNR14 value apu =
    setChannel1 (pulseWriteNRx4 value apu.channel1) apu


writeNR21 : Int -> APU -> APU
writeNR21 value apu =
    setChannel2 (pulseWriteNRx1 value apu.channel2) apu


writeNR22 : Int -> APU -> APU
writeNR22 value apu =
    setChannel2 (pulseWriteNRx2 value apu.channel2) apu


writeNR23 : Int -> APU -> APU
writeNR23 value apu =
    setChannel2 (pulseWriteNRx3 value apu.channel2) apu


writeNR24 : Int -> APU -> APU
writeNR24 value apu =
    setChannel2 (pulseWriteNRx4 value apu.channel2) apu


writeNR30 : Int -> APU -> APU
writeNR30 value apu =
    setChannel3 (waveWriteNRx0 value apu.channel3) apu


writeNR31 : Int -> APU -> APU
writeNR31 value apu =
    setChannel3 (waveWriteNRx1 value apu.channel3) apu


writeNR32 : Int -> APU -> APU
writeNR32 value apu =
    setChannel3 (waveWriteNRx2 value apu.channel3) apu


writeNR33 : Int -> APU -> APU
writeNR33 value apu =
    setChannel3 (waveWriteNRx3 value apu.channel3) apu


writeNR34 : Int -> APU -> APU
writeNR34 value apu =
    setChannel3 (waveWriteNRx4 value apu.channel3) apu


writeNR41 : Int -> APU -> APU
writeNR41 value apu =
    setChannel4 (noiseWriteNRx1 value apu.channel4) apu


writeNR42 : Int -> APU -> APU
writeNR42 value apu =
    setChannel4 (noiseWriteNRx2 value apu.channel4) apu


writeNR43 : Int -> APU -> APU
writeNR43 value apu =
    setChannel4 (noiseWriteNRx3 value apu.channel4) apu


writeNR44 : Int -> APU -> APU
writeNR44 value apu =
    setChannel4 (noiseWriteNRx4 value apu.channel4) apu


writeNR50 : Int -> APU -> APU
writeNR50 value apu =
    let
        vinLeftEnable =
            Bitwise.and bit7Mask value == bit7Mask

        vinRightEnable =
            Bitwise.and bit3Mask value == bit3Mask

        leftVolume =
            value
                |> Bitwise.and 0x70
                |> Bitwise.shiftRightZfBy 4

        rightVolume =
            Bitwise.and 0x07 value
    in
    { channel1 = apu.channel1
    , channel2 = apu.channel2
    , channel3 = apu.channel3
    , channel4 = apu.channel4
    , sampleBuffer = apu.sampleBuffer
    , cycleAccumulator = apu.cycleAccumulator
    , frameSequencerCounter = apu.frameSequencerCounter
    , frameSequence = apu.frameSequence
    , enabled = apu.enabled
    , powerOn = apu.powerOn
    , leftVolume = leftVolume
    , rightVolume = rightVolume
    , vinLeftEnable = vinLeftEnable
    , vinRightEnable = vinRightEnable
    , enabledChannels = apu.enabledChannels
    }


writeNR51 : Int -> APU -> APU
writeNR51 value apu =
    { channel1 = apu.channel1
    , channel2 = apu.channel2
    , channel3 = apu.channel3
    , channel4 = apu.channel4
    , sampleBuffer = apu.sampleBuffer
    , cycleAccumulator = apu.cycleAccumulator
    , frameSequencerCounter = apu.frameSequencerCounter
    , frameSequence = apu.frameSequence
    , enabled = apu.enabled
    , powerOn = apu.powerOn
    , leftVolume = apu.leftVolume
    , rightVolume = apu.rightVolume
    , vinLeftEnable = apu.vinLeftEnable
    , vinRightEnable = apu.vinRightEnable
    , enabledChannels =
        { channel4Left =
            Bitwise.and bit7Mask value == bit7Mask
        , channel3Left =
            Bitwise.and bit6Mask value == bit6Mask
        , channel2Left =
            Bitwise.and bit5Mask value == bit5Mask
        , channel1Left =
            Bitwise.and bit4Mask value == bit4Mask
        , channel4Right =
            Bitwise.and bit3Mask value == bit3Mask
        , channel3Right =
            Bitwise.and bit2Mask value == bit2Mask
        , channel2Right =
            Bitwise.and bit1Mask value == bit1Mask
        , channel1Right =
            Bitwise.and bit0Mask value == bit0Mask
        }
    }


writeNR52 : Int -> APU -> APU
writeNR52 value apu =
    let
        powerOn =
            Bitwise.and bit7Mask value == bit7Mask
    in
    if powerOn then
        -- Only turning the sound off resets it: games also write this while it is on.
        setPowerOn apu

    else
        { channel1 = pulseReset apu.channel1
        , channel2 = pulseReset apu.channel2
        , channel3 = waveReset apu.channel3
        , channel4 = noiseReset apu.channel4
        , sampleBuffer = apu.sampleBuffer
        , cycleAccumulator = apu.cycleAccumulator
        , frameSequencerCounter = apu.frameSequencerCounter
        , frameSequence = apu.frameSequence
        , enabled = apu.enabled
        , powerOn = False
        , leftVolume = 0
        , rightVolume = 0
        , vinLeftEnable = False
        , vinRightEnable = False
        , enabledChannels =
            { channel1Left = False
            , channel2Left = False
            , channel3Left = False
            , channel4Left = False
            , channel1Right = False
            , channel2Right = False
            , channel3Right = False
            , channel4Right = False
            }
        }


setPowerOn : APU -> APU
setPowerOn apu =
    { channel1 = apu.channel1
    , channel2 = apu.channel2
    , channel3 = apu.channel3
    , channel4 = apu.channel4
    , sampleBuffer = apu.sampleBuffer
    , cycleAccumulator = apu.cycleAccumulator
    , frameSequencerCounter = apu.frameSequencerCounter
    , frameSequence = apu.frameSequence
    , enabled = apu.enabled
    , powerOn = True
    , leftVolume = apu.leftVolume
    , rightVolume = apu.rightVolume
    , vinLeftEnable = apu.vinLeftEnable
    , vinRightEnable = apu.vinRightEnable
    , enabledChannels = apu.enabledChannels
    }


apuWriteWaveRam : Int -> Int -> APU -> APU
apuWriteWaveRam address value apu =
    setChannel3 (waveWriteWaveRam address value apu.channel3) apu


readNR10 : APU -> Int
readNR10 apu =
    pulseReadNRx0 apu.channel1


readNR11 : APU -> Int
readNR11 apu =
    pulseReadNRx1 apu.channel1


readNR12 : APU -> Int
readNR12 apu =
    pulseReadNRx2 apu.channel1


readNR13 : APU -> Int
readNR13 apu =
    pulseReadNRx3 apu.channel1


readNR14 : APU -> Int
readNR14 apu =
    pulseReadNRx4 apu.channel1


readNR21 : APU -> Int
readNR21 apu =
    pulseReadNRx1 apu.channel2


readNR22 : APU -> Int
readNR22 apu =
    pulseReadNRx2 apu.channel2


readNR23 : APU -> Int
readNR23 apu =
    pulseReadNRx3 apu.channel2


readNR24 : APU -> Int
readNR24 apu =
    pulseReadNRx4 apu.channel2


readNR30 : APU -> Int
readNR30 apu =
    waveReadNRx0 apu.channel3


readNR31 : APU -> Int
readNR31 apu =
    waveReadNRx1 apu.channel3


readNR32 : APU -> Int
readNR32 apu =
    waveReadNRx2 apu.channel3


readNR33 : APU -> Int
readNR33 apu =
    waveReadNRx3 apu.channel3


readNR34 : APU -> Int
readNR34 apu =
    waveReadNRx4 apu.channel3


readNR41 : APU -> Int
readNR41 apu =
    noiseReadNRx1 apu.channel4


readNR42 : APU -> Int
readNR42 apu =
    noiseReadNRx2 apu.channel4


readNR43 : APU -> Int
readNR43 apu =
    noiseReadNRx3 apu.channel4


readNR44 : APU -> Int
readNR44 apu =
    noiseReadNRx4 apu.channel4


readNR50 : APU -> Int
readNR50 apu =
    boolToBit apu.vinLeftEnable
        |> Bitwise.shiftLeftBy 3
        |> Bitwise.or apu.leftVolume
        |> Bitwise.shiftLeftBy 1
        |> Bitwise.or (boolToBit apu.vinRightEnable)
        |> Bitwise.shiftLeftBy 3
        |> Bitwise.or apu.rightVolume


readNR51 : APU -> Int
readNR51 apu =
    0x00
        |> Bitwise.or (boolToBit apu.enabledChannels.channel4Left)
        |> Bitwise.shiftLeftBy 1
        |> Bitwise.or (boolToBit apu.enabledChannels.channel3Left)
        |> Bitwise.shiftLeftBy 1
        |> Bitwise.or (boolToBit apu.enabledChannels.channel2Left)
        |> Bitwise.shiftLeftBy 1
        |> Bitwise.or (boolToBit apu.enabledChannels.channel1Left)
        |> Bitwise.shiftLeftBy 1
        |> Bitwise.or (boolToBit apu.enabledChannels.channel4Right)
        |> Bitwise.shiftLeftBy 1
        |> Bitwise.or (boolToBit apu.enabledChannels.channel3Right)
        |> Bitwise.shiftLeftBy 1
        |> Bitwise.or (boolToBit apu.enabledChannels.channel2Right)
        |> Bitwise.shiftLeftBy 1
        |> Bitwise.or (boolToBit apu.enabledChannels.channel1Right)


readNR52 : APU -> Int
readNR52 apu =
    0x00
        |> Bitwise.or (boolToBit apu.powerOn)
        |> Bitwise.shiftLeftBy 4
        |> Bitwise.or (boolToBit apu.channel4.enabled)
        |> Bitwise.shiftLeftBy 1
        |> Bitwise.or (boolToBit apu.channel3.enabled)
        |> Bitwise.shiftLeftBy 1
        |> Bitwise.or (boolToBit apu.channel2.enabled)
        |> Bitwise.shiftLeftBy 1
        |> Bitwise.or (boolToBit apu.channel1.enabled)
        |> Bitwise.or 0x70


apuReadWaveRam : Int -> APU -> Int
apuReadWaveRam address apu =
    waveReadWaveRam address apu.channel3



-- Internal


mixSamples : PulseChannel -> PulseChannel -> WaveChannel -> NoiseChannel -> APU -> ( Float, Float )
mixSamples channel1 channel2 channel3 channel4 { leftVolume, rightVolume, enabledChannels } =
    let
        channel1Sample =
            pulseSample channel1

        channel2Sample =
            pulseSample channel2

        channel3Sample =
            waveSample channel3

        channel4Sample =
            noiseSample channel4

        left =
            let
                leftChannel1 =
                    if enabledChannels.channel1Left then
                        channel1Sample

                    else
                        silence

                leftChannel2 =
                    if enabledChannels.channel2Left then
                        channel2Sample

                    else
                        silence

                leftChannel3 =
                    if enabledChannels.channel3Left then
                        channel3Sample

                    else
                        silence

                leftChannel4 =
                    if enabledChannels.channel4Left then
                        channel4Sample

                    else
                        silence
            in
            ((leftChannel1 + leftChannel2 + leftChannel3 + leftChannel4) / 4) * (toFloat leftVolume * (1 / 7))

        right =
            let
                rightChannel1 =
                    if enabledChannels.channel1Right then
                        channel1Sample

                    else
                        silence

                rightChannel2 =
                    if enabledChannels.channel2Right then
                        channel2Sample

                    else
                        silence

                rightChannel3 =
                    if enabledChannels.channel3Right then
                        channel3Sample

                    else
                        silence

                rightChannel4 =
                    if enabledChannels.channel4Right then
                        channel4Sample

                    else
                        silence
            in
            ((rightChannel1 + rightChannel2 + rightChannel3 + rightChannel4) / 4) * (toFloat rightVolume * (1 / 7))
    in
    ( left, right )


pulseFrameSequencerStep : Int -> PulseChannel -> PulseChannel
pulseFrameSequencerStep sequence channel =
    case sequence of
        0 ->
            pulseClockLengthCounter channel

        2 ->
            clockSweepUnit (pulseClockLengthCounter channel)

        4 ->
            pulseClockLengthCounter channel

        6 ->
            clockSweepUnit (pulseClockLengthCounter channel)

        7 ->
            pulseClockVolumeEnvelope channel

        _ ->
            channel


waveFrameSequencerStep : Int -> WaveChannel -> WaveChannel
waveFrameSequencerStep sequence channel =
    case sequence of
        0 ->
            waveClockLengthCounter channel

        2 ->
            waveClockLengthCounter channel

        4 ->
            waveClockLengthCounter channel

        6 ->
            waveClockLengthCounter channel

        _ ->
            channel


noiseFrameSequencerStep : Int -> NoiseChannel -> NoiseChannel
noiseFrameSequencerStep sequence channel =
    case sequence of
        0 ->
            noiseClockLengthCounter channel

        2 ->
            noiseClockLengthCounter channel

        4 ->
            noiseClockLengthCounter channel

        6 ->
            noiseClockLengthCounter channel

        7 ->
            noiseClockVolumeEnvelope channel

        _ ->
            channel


setChannel1 : PulseChannel -> APU -> APU
setChannel1 channel apu =
    { channel1 = channel
    , channel2 = apu.channel2
    , channel3 = apu.channel3
    , channel4 = apu.channel4
    , sampleBuffer = apu.sampleBuffer
    , cycleAccumulator = apu.cycleAccumulator
    , frameSequencerCounter = apu.frameSequencerCounter
    , frameSequence = apu.frameSequence
    , enabled = apu.enabled
    , powerOn = apu.powerOn
    , leftVolume = apu.leftVolume
    , rightVolume = apu.rightVolume
    , vinLeftEnable = apu.vinLeftEnable
    , vinRightEnable = apu.vinRightEnable
    , enabledChannels = apu.enabledChannels
    }


setChannel2 : PulseChannel -> APU -> APU
setChannel2 channel apu =
    { channel1 = apu.channel1
    , channel2 = channel
    , channel3 = apu.channel3
    , channel4 = apu.channel4
    , sampleBuffer = apu.sampleBuffer
    , cycleAccumulator = apu.cycleAccumulator
    , frameSequencerCounter = apu.frameSequencerCounter
    , frameSequence = apu.frameSequence
    , enabled = apu.enabled
    , powerOn = apu.powerOn
    , leftVolume = apu.leftVolume
    , rightVolume = apu.rightVolume
    , vinLeftEnable = apu.vinLeftEnable
    , vinRightEnable = apu.vinRightEnable
    , enabledChannels = apu.enabledChannels
    }


setChannel3 : WaveChannel -> APU -> APU
setChannel3 channel apu =
    { channel1 = apu.channel1
    , channel2 = apu.channel2
    , channel3 = channel
    , channel4 = apu.channel4
    , sampleBuffer = apu.sampleBuffer
    , cycleAccumulator = apu.cycleAccumulator
    , frameSequencerCounter = apu.frameSequencerCounter
    , frameSequence = apu.frameSequence
    , enabled = apu.enabled
    , powerOn = apu.powerOn
    , leftVolume = apu.leftVolume
    , rightVolume = apu.rightVolume
    , vinLeftEnable = apu.vinLeftEnable
    , vinRightEnable = apu.vinRightEnable
    , enabledChannels = apu.enabledChannels
    }


setChannel4 : NoiseChannel -> APU -> APU
setChannel4 channel apu =
    { channel1 = apu.channel1
    , channel2 = apu.channel2
    , channel3 = apu.channel3
    , channel4 = channel
    , sampleBuffer = apu.sampleBuffer
    , cycleAccumulator = apu.cycleAccumulator
    , frameSequencerCounter = apu.frameSequencerCounter
    , frameSequence = apu.frameSequence
    , enabled = apu.enabled
    , powerOn = apu.powerOn
    , leftVolume = apu.leftVolume
    , rightVolume = apu.rightVolume
    , vinLeftEnable = apu.vinLeftEnable
    , vinRightEnable = apu.vinRightEnable
    , enabledChannels = apu.enabledChannels
    }



-- CPU


type alias CPU =
    { af : Int
    , bc : Int
    , de : Int
    , hl : Int
    , pc : Int
    , sp : Int
    , halted : Bool
    , interruptFlag : Int
    , interruptEnable : Int
    , interruptMasterEnable : Bool
    }


cpuInit : CPU
cpuInit =
    { af = 0x01B0
    , bc = 0x13
    , de = 0xD8
    , hl = 0x014D
    , pc = 0x0100
    , sp = 0xFFFE
    , halted = False
    , interruptFlag = 0xE1
    , interruptEnable = 0x00
    , interruptMasterEnable = True
    }


readRegisterA : CPU -> Int
readRegisterA cpu =
    Bitwise.shiftRightZfBy 8 cpu.af


readRegisterB : CPU -> Int
readRegisterB cpu =
    Bitwise.shiftRightZfBy 8 cpu.bc


readRegisterC : CPU -> Int
readRegisterC cpu =
    Bitwise.and 0xFF cpu.bc


readRegisterD : CPU -> Int
readRegisterD cpu =
    Bitwise.shiftRightZfBy 8 cpu.de


readRegisterE : CPU -> Int
readRegisterE cpu =
    Bitwise.and 0xFF cpu.de


readRegisterF : CPU -> Int
readRegisterF cpu =
    Bitwise.and 0xFF cpu.af


readRegisterH : CPU -> Int
readRegisterH cpu =
    Bitwise.shiftRightZfBy 8 cpu.hl


readRegisterL : CPU -> Int
readRegisterL cpu =
    Bitwise.and 0xFF cpu.hl


readRegisterAF : CPU -> Int
readRegisterAF =
    .af


readRegisterBC : CPU -> Int
readRegisterBC =
    .bc


readRegisterDE : CPU -> Int
readRegisterDE =
    .de


readRegisterHL : CPU -> Int
readRegisterHL =
    .hl


readRegisterPC : CPU -> Int
readRegisterPC =
    .pc


readRegisterSP : CPU -> Int
readRegisterSP =
    .sp


writeRegisterA : Int -> CPU -> CPU
writeRegisterA value cpu =
    { af = Bitwise.and 0xFF cpu.af |> Bitwise.or (Bitwise.shiftLeftBy 8 value)
    , bc = cpu.bc
    , de = cpu.de
    , hl = cpu.hl
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = cpu.halted
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


writeRegisterB : Int -> CPU -> CPU
writeRegisterB value cpu =
    { af = cpu.af
    , bc = Bitwise.and 0xFF cpu.bc |> Bitwise.or (Bitwise.shiftLeftBy 8 value)
    , de = cpu.de
    , hl = cpu.hl
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = cpu.halted
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


writeRegisterC : Int -> CPU -> CPU
writeRegisterC value cpu =
    { af = cpu.af
    , bc = Bitwise.and 0xFF00 cpu.bc |> Bitwise.or value
    , de = cpu.de
    , hl = cpu.hl
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = cpu.halted
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


writeRegisterD : Int -> CPU -> CPU
writeRegisterD value cpu =
    { af = cpu.af
    , bc = cpu.bc
    , de = Bitwise.and 0xFF cpu.de |> Bitwise.or (Bitwise.shiftLeftBy 8 value)
    , hl = cpu.hl
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = cpu.halted
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


writeRegisterE : Int -> CPU -> CPU
writeRegisterE value cpu =
    { af = cpu.af
    , bc = cpu.bc
    , de = Bitwise.and 0xFF00 cpu.de |> Bitwise.or value
    , hl = cpu.hl
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = cpu.halted
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


writeRegisterF : Int -> CPU -> CPU
writeRegisterF value cpu =
    { af = Bitwise.and 0xFF00 cpu.af |> Bitwise.or value
    , bc = cpu.bc
    , de = cpu.de
    , hl = cpu.hl
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = cpu.halted
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


writeRegisterH : Int -> CPU -> CPU
writeRegisterH value cpu =
    { af = cpu.af
    , bc = cpu.bc
    , de = cpu.de
    , hl = Bitwise.and 0xFF cpu.hl |> Bitwise.or (Bitwise.shiftLeftBy 8 value)
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = cpu.halted
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


writeRegisterL : Int -> CPU -> CPU
writeRegisterL value cpu =
    { af = cpu.af
    , bc = cpu.bc
    , de = cpu.de
    , hl = Bitwise.and 0xFF00 cpu.hl |> Bitwise.or value
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = cpu.halted
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


writeRegisterAAndF : Int -> Int -> CPU -> CPU
writeRegisterAAndF a f cpu =
    { af = Bitwise.or (Bitwise.and 0xFF00 (Bitwise.shiftLeftBy 8 a)) f
    , bc = cpu.bc
    , de = cpu.de
    , hl = cpu.hl
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = cpu.halted
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


writeRegisterAF : Int -> CPU -> CPU
writeRegisterAF value cpu =
    { af = Bitwise.and 0xFFF0 value -- The lowest 4 bits are always discarded for the F register as per spec
    , bc = cpu.bc
    , de = cpu.de
    , hl = cpu.hl
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = cpu.halted
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


writeRegisterBC : Int -> CPU -> CPU
writeRegisterBC value cpu =
    { af = cpu.af
    , bc = Bitwise.and 0xFFFF value
    , de = cpu.de
    , hl = cpu.hl
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = cpu.halted
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


writeRegisterDE : Int -> CPU -> CPU
writeRegisterDE value cpu =
    { af = cpu.af
    , bc = cpu.bc
    , de = Bitwise.and 0xFFFF value
    , hl = cpu.hl
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = cpu.halted
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


writeRegisterHL : Int -> CPU -> CPU
writeRegisterHL value cpu =
    { af = cpu.af
    , bc = cpu.bc
    , de = cpu.de
    , hl = Bitwise.and 0xFFFF value
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = cpu.halted
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


writeRegisterPC : Int -> CPU -> CPU
writeRegisterPC value cpu =
    { af = cpu.af
    , bc = cpu.bc
    , de = cpu.de
    , hl = cpu.hl
    , pc = Bitwise.and 0xFFFF value
    , sp = cpu.sp
    , halted = cpu.halted
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


writeRegisterSP : Int -> CPU -> CPU
writeRegisterSP value cpu =
    { af = cpu.af
    , bc = cpu.bc
    , de = cpu.de
    , hl = cpu.hl
    , pc = cpu.pc
    , sp = Bitwise.and 0xFFFF value
    , halted = cpu.halted
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


setInterruptFlag : Int -> CPU -> CPU
setInterruptFlag value cpu =
    { af = cpu.af
    , bc = cpu.bc
    , de = cpu.de
    , hl = cpu.hl
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = cpu.halted
    , interruptFlag = value
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


setInterruptEnable : Int -> CPU -> CPU
setInterruptEnable value cpu =
    { af = cpu.af
    , bc = cpu.bc
    , de = cpu.de
    , hl = cpu.hl
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = cpu.halted
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = value
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


setInterruptMasterEnable : Bool -> CPU -> CPU
setInterruptMasterEnable value cpu =
    { af = cpu.af
    , bc = cpu.bc
    , de = cpu.de
    , hl = cpu.hl
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = cpu.halted
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = value
    }


setHalted : Bool -> CPU -> CPU
setHalted value cpu =
    { af = cpu.af
    , bc = cpu.bc
    , de = cpu.de
    , hl = cpu.hl
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = value
    , interruptFlag = cpu.interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = cpu.interruptMasterEnable
    }


setInterruptData : Bool -> Int -> Bool -> CPU -> CPU
setInterruptData interruptMasterEnable interruptFlag halted cpu =
    { af = cpu.af
    , bc = cpu.bc
    , de = cpu.de
    , hl = cpu.hl
    , pc = cpu.pc
    , sp = cpu.sp
    , halted = halted
    , interruptFlag = interruptFlag
    , interruptEnable = cpu.interruptEnable
    , interruptMasterEnable = interruptMasterEnable
    }



-- CPU CONDITION


type Condition
    = Always
    | IfZero
    | NotZero
    | IfCarry
    | NotCarry


check : Condition -> Int -> Bool
check condition flags =
    case condition of
        Always ->
            True

        IfZero ->
            getFlag Zero flags

        NotZero ->
            getFlag Zero flags |> not

        IfCarry ->
            getFlag Carry flags

        NotCarry ->
            getFlag Carry flags |> not



-- CARTRIDGE CARTRIDGETYPE


type CartridgeType
    = RomOnly
    | TypeMBC1
    | MBC1Ram
    | MBC1RamBattery
    | MBC2
    | MBC2Battery
    | RomRam
    | RomRamBattery
    | MMM01
    | MMM01Ram
    | MMM01RamBattery
    | MBC3TimerBattery
    | MBC3TimerRamBattery
    | TypeMBC3
    | MBC3Ram
    | MBC3RamBattery
    | TypeMBC5
    | MBC5Ram
    | MBC5RamBattery
    | MBC5Rumble
    | MBC5RumbleRam
    | MBC5RumbleRamBattery
    | MBC6
    | MBC7SensorRumbleRamBattery
    | PocketCamera
    | BandaiTama5
    | HuC3
    | HuC1RamBattery
    | Unknown


fromId : Int -> CartridgeType
fromId byte =
    case byte of
        0x00 ->
            RomOnly

        0x01 ->
            TypeMBC1

        0x02 ->
            MBC1Ram

        0x03 ->
            MBC1RamBattery

        0x05 ->
            MBC2

        0x06 ->
            MBC2Battery

        0x08 ->
            RomRam

        0x09 ->
            RomRamBattery

        0x0B ->
            MMM01

        0x0C ->
            MMM01Ram

        0x0D ->
            MMM01RamBattery

        0x0F ->
            MBC3TimerBattery

        0x10 ->
            MBC3TimerRamBattery

        0x11 ->
            TypeMBC3

        0x12 ->
            MBC3Ram

        0x13 ->
            MBC3RamBattery

        0x19 ->
            TypeMBC5

        0x1A ->
            MBC5Ram

        0x1B ->
            MBC5RamBattery

        0x1C ->
            MBC5Rumble

        0x1D ->
            MBC5RumbleRam

        0x1E ->
            MBC5RumbleRamBattery

        0x20 ->
            MBC6

        0x22 ->
            MBC7SensorRumbleRamBattery

        0xFC ->
            PocketCamera

        0xFD ->
            BandaiTama5

        0xFE ->
            HuC3

        0xFF ->
            HuC1RamBattery

        _ ->
            Unknown



-- ROMMETADATA


type alias RomMetadata =
    { name : String
    , cartridgeType : CartridgeType
    , romSize : Int
    , ramSize : Int
    }


romMetadataFromBytes : Array Int -> RomMetadata
romMetadataFromBytes bytes =
    { name =
        Array.slice 0x0134 0x0144 bytes
            |> Array.map Char.fromCode
            |> Array.toList
            |> List.filter (\char -> char /= Char.fromCode 0)
            |> String.fromList
    , cartridgeType = Array.get 0x0147 bytes |> Maybe.map fromId |> Maybe.withDefault Unknown
    , romSize =
        Array.get 0x0148 bytes
            |> Maybe.map (\romSize -> Bitwise.shiftLeftBy romSize (32 * 1024))
            |> Maybe.withDefault 0
    , ramSize = Array.get 0x0149 bytes |> Maybe.map mapRamSize |> Maybe.withDefault 0
    }


mapRamSize : Int -> Int
mapRamSize byte =
    case byte of
        0x00 ->
            0

        0x01 ->
            2 * 1024

        0x02 ->
            8 * 1024

        0x03 ->
            32 * 1024

        0x04 ->
            128 * 2014

        0x05 ->
            64 * 2014

        _ ->
            0



-- CARTRIDGE


type alias Cartridge =
    { bytes : Array Int
    , ram : RAM
    , selectedRomBank : Int
    , selectedRamBank : Int
    , ramEnabled : Bool
    , mbc1BankingMode : MBC1BankingMode
    , memoryBankController : MemoryBankController
    }


type MemoryBankController
    = ROM
    | MBC1
    | MBC3
    | MBC5


type MBC1BankingMode
    = ROMBanking
    | RAMBanking


cartridgeFromBytes : Array Int -> Maybe Cartridge
cartridgeFromBytes romBytes =
    let
        memoryBankController =
            case (romMetadataFromBytes romBytes).cartridgeType of
                RomOnly ->
                    Just ROM

                RomRam ->
                    Just ROM

                RomRamBattery ->
                    Just ROM

                TypeMBC1 ->
                    Just MBC1

                MBC1Ram ->
                    Just MBC1

                MBC1RamBattery ->
                    Just MBC1

                TypeMBC3 ->
                    Just MBC3

                MBC3Ram ->
                    Just MBC3

                MBC3RamBattery ->
                    Just MBC3

                TypeMBC5 ->
                    Just MBC5

                MBC5Ram ->
                    Just MBC5

                MBC5RamBattery ->
                    Just MBC5

                MBC5Rumble ->
                    Just MBC5

                MBC5RumbleRam ->
                    Just MBC5

                MBC5RumbleRamBattery ->
                    Just MBC5

                _ ->
                    Nothing
    in
    memoryBankController
        |> Maybe.map
            (\memoryBankController2 ->
                { bytes = romBytes

                -- Elm OS saves this with everything else, so only as much as the cartridge
                -- says it has (and 8 KiB when it says none, as some homebrew does).
                , ram = initZero (cartridgeRamSize romBytes)
                , selectedRomBank = 0x01
                , selectedRamBank = 0x00
                , ramEnabled = False
                , mbc1BankingMode = ROMBanking
                , memoryBankController = memoryBankController2
                }
            )


{-| The cartridge's RAM in bytes, from byte 0x149 of its header.
-}
cartridgeRamSize : Array Int -> Int
cartridgeRamSize romBytes =
    case Array.get 0x0149 romBytes of
        Just 0x03 ->
            32 * 1024

        Just 0x04 ->
            128 * 1024

        Just 0x05 ->
            64 * 1024

        _ ->
            8 * 1024


cartridgeReadWord8 : Cartridge -> MemoryAddress -> Int
cartridgeReadWord8 cartridge address =
    if address <= 0x3FFF then
        case Array.get address cartridge.bytes of
            Just byte ->
                byte

            Nothing ->
                0xFF

    else if address >= 0x4000 && address <= 0x7FFF then
        let
            selectedRomBank =
                if cartridge.memoryBankController == MBC1 then
                    -- The two bits written at 0x4000 are the bank's high bits in both modes.
                    cartridge.selectedRomBank + Bitwise.shiftLeftBy 5 (Bitwise.and 0x03 cartridge.selectedRamBank)

                else
                    cartridge.selectedRomBank

            -- A cartridge only looks at as many of the bits as it has banks for.
            romBanks =
                max 2 ((Array.length cartridge.bytes + romBankSize - 1) // romBankSize)

            offset =
                (address - 0x4000) + (modBy romBanks selectedRomBank * romBankSize)
        in
        case Array.get offset cartridge.bytes of
            Just byte ->
                byte

            Nothing ->
                0xFF

    else if address >= 0xA000 && address <= 0xBFFF then
        ramReadWord8 cartridge.ram (cartridgeRamOffset address cartridge)

    else
        0xFF


cartridgeWriteWord8 : MemoryAddress -> Int -> Cartridge -> Cartridge
cartridgeWriteWord8 address value cartridge =
    if address <= 0x1FFF then
        setRamEnabled (value == 0x0A) cartridge

    else if address >= 0x2000 && address <= 0x3FFF then
        let
            modifiedValue =
                case cartridge.memoryBankController of
                    ROM ->
                        value

                    MBC1 ->
                        Bitwise.and 0x1F value |> zeroToOne

                    MBC3 ->
                        Bitwise.and 0x7F value |> zeroToOne

                    MBC5 ->
                        if address >= 0x3000 then
                            let
                                highBit =
                                    Bitwise.shiftLeftBy 8 (Bitwise.and 0x01 value)

                                lowBits =
                                    Bitwise.and 0xFF cartridge.selectedRomBank
                            in
                            highBit + lowBits

                        else
                            value
        in
        setSelectedRomBank modifiedValue cartridge

    else if address >= 0x4000 && address <= 0x5FFF then
        setSelectedRamBank
            (if cartridge.memoryBankController == MBC5 then
                -- Only the banks there are: cartridges that rumble have the motor in bit 3.
                modBy (cartridgeRamSize cartridge.bytes // ramBankSize) value

             else
                value
            )
            cartridge

    else if address >= 0x6000 && address <= 0x7FFF && cartridge.memoryBankController == MBC1 then
        let
            mode =
                if Bitwise.and 0x01 value == 0x01 then
                    RAMBanking

                else
                    ROMBanking
        in
        setMbc1BankingMode mode cartridge

    else if address >= 0xA000 && address <= 0xBFFF then
        setRam (ramWriteWord8 (cartridgeRamOffset address cartridge) value cartridge.ram) cartridge

    else
        cartridge



-- Internal


{-| Where in the cartridge's RAM an address from 0xA000 to 0xBFFF is.
-}
cartridgeRamOffset : MemoryAddress -> Cartridge -> Int
cartridgeRamOffset address cartridge =
    let
        selectedRamBank =
            if cartridge.memoryBankController == MBC1 then
                case cartridge.mbc1BankingMode of
                    ROMBanking ->
                        0

                    RAMBanking ->
                        modBy
                            (max 1 (cartridgeRamSize cartridge.bytes // ramBankSize))
                            (Bitwise.and 0x03 cartridge.selectedRamBank)

            else
                cartridge.selectedRamBank
    in
    (address - 0xA000) + (selectedRamBank * ramBankSize)


romBankSize : Int
romBankSize =
    0x4000


ramBankSize : Int
ramBankSize =
    0x2000


zeroToOne : Int -> Int
zeroToOne value =
    if value == 0x00 then
        0x01

    else
        value


setSelectedRomBank : Int -> Cartridge -> Cartridge
setSelectedRomBank value cartridge =
    { bytes = cartridge.bytes
    , ram = cartridge.ram
    , selectedRomBank = value
    , selectedRamBank = cartridge.selectedRamBank
    , ramEnabled = cartridge.ramEnabled
    , mbc1BankingMode = cartridge.mbc1BankingMode
    , memoryBankController = cartridge.memoryBankController
    }


setSelectedRamBank : Int -> Cartridge -> Cartridge
setSelectedRamBank value cartridge =
    { bytes = cartridge.bytes
    , ram = cartridge.ram
    , selectedRomBank = cartridge.selectedRomBank
    , selectedRamBank = value
    , ramEnabled = cartridge.ramEnabled
    , mbc1BankingMode = cartridge.mbc1BankingMode
    , memoryBankController = cartridge.memoryBankController
    }


setRam : RAM -> Cartridge -> Cartridge
setRam value cartridge =
    { bytes = cartridge.bytes
    , ram = value
    , selectedRomBank = cartridge.selectedRomBank
    , selectedRamBank = cartridge.selectedRamBank
    , ramEnabled = cartridge.ramEnabled
    , mbc1BankingMode = cartridge.mbc1BankingMode
    , memoryBankController = cartridge.memoryBankController
    }


setRamEnabled : Bool -> Cartridge -> Cartridge
setRamEnabled value cartridge =
    { bytes = cartridge.bytes
    , ram = cartridge.ram
    , selectedRomBank = cartridge.selectedRomBank
    , selectedRamBank = cartridge.selectedRamBank
    , ramEnabled = value
    , mbc1BankingMode = cartridge.mbc1BankingMode
    , memoryBankController = cartridge.memoryBankController
    }


setMbc1BankingMode : MBC1BankingMode -> Cartridge -> Cartridge
setMbc1BankingMode value cartridge =
    { bytes = cartridge.bytes
    , ram = cartridge.ram
    , selectedRomBank = cartridge.selectedRomBank
    , selectedRamBank = cartridge.selectedRamBank
    , ramEnabled = cartridge.ramEnabled
    , mbc1BankingMode = value
    , memoryBankController = cartridge.memoryBankController
    }



-- JOYPAD


type alias Joypad =
    { selectDirectionKeys : Bool
    , selectButtonKeys : Bool
    , upPressed : Bool
    , downPressed : Bool
    , leftPressed : Bool
    , rightPressed : Bool
    , aPressed : Bool
    , bPressed : Bool
    , startPressed : Bool
    , selectPressed : Bool
    , triggeredInterrupt : Bool
    }


type GameBoyButton
    = Up
    | Down
    | Left
    | Right
    | A
    | B
    | Start
    | Select


joypadInit : Joypad
joypadInit =
    { selectDirectionKeys = False
    , selectButtonKeys = False
    , upPressed = False
    , downPressed = False
    , leftPressed = False
    , rightPressed = False
    , aPressed = False
    , bPressed = False
    , startPressed = False
    , selectPressed = False
    , triggeredInterrupt = False
    }


readRegister : Joypad -> Int
readRegister joypad =
    let
        bitmasks =
            if joypad.selectDirectionKeys then
                [ 0xD0 -- 1101 0000
                , conditionalBitmask joypad.downPressed bit3Mask
                , conditionalBitmask joypad.upPressed bit2Mask
                , conditionalBitmask joypad.leftPressed bit1Mask
                , conditionalBitmask joypad.rightPressed bit0Mask
                ]

            else if joypad.selectButtonKeys then
                [ 0xE0 -- 1110 0000
                , conditionalBitmask joypad.startPressed bit3Mask
                , conditionalBitmask joypad.selectPressed bit2Mask
                , conditionalBitmask joypad.bPressed bit1Mask
                , conditionalBitmask joypad.aPressed bit0Mask
                ]

            else
                -- 1100 0000
                [ 0xC0 ]
    in
    bitmasks
        |> List.foldr Bitwise.or 0x00
        |> Bitwise.complement
        |> Bitwise.and 0xFF


writeRegister : Int -> Joypad -> Joypad
writeRegister value joypad =
    { joypad
        | selectButtonKeys = Bitwise.and bit5Mask value /= bit5Mask
        , selectDirectionKeys = Bitwise.and bit4Mask value /= bit4Mask
    }



-- Performance Optimized Setters


setUpPressed : Bool -> Joypad -> Joypad
setUpPressed value joypad =
    { selectDirectionKeys = joypad.selectDirectionKeys
    , selectButtonKeys = joypad.selectButtonKeys
    , upPressed = value
    , downPressed = joypad.downPressed
    , leftPressed = joypad.leftPressed
    , rightPressed = joypad.rightPressed
    , aPressed = joypad.aPressed
    , bPressed = joypad.bPressed
    , startPressed = joypad.startPressed
    , selectPressed = joypad.selectPressed
    , triggeredInterrupt = joypad.triggeredInterrupt
    }


setDownPressed : Bool -> Joypad -> Joypad
setDownPressed value joypad =
    { selectDirectionKeys = joypad.selectDirectionKeys
    , selectButtonKeys = joypad.selectButtonKeys
    , upPressed = joypad.upPressed
    , downPressed = value
    , leftPressed = joypad.leftPressed
    , rightPressed = joypad.rightPressed
    , aPressed = joypad.aPressed
    , bPressed = joypad.bPressed
    , startPressed = joypad.startPressed
    , selectPressed = joypad.selectPressed
    , triggeredInterrupt = joypad.triggeredInterrupt
    }


setLeftPressed : Bool -> Joypad -> Joypad
setLeftPressed value joypad =
    { selectDirectionKeys = joypad.selectDirectionKeys
    , selectButtonKeys = joypad.selectButtonKeys
    , upPressed = joypad.upPressed
    , downPressed = joypad.downPressed
    , leftPressed = value
    , rightPressed = joypad.rightPressed
    , aPressed = joypad.aPressed
    , bPressed = joypad.bPressed
    , startPressed = joypad.startPressed
    , selectPressed = joypad.selectPressed
    , triggeredInterrupt = joypad.triggeredInterrupt
    }


setRightPressed : Bool -> Joypad -> Joypad
setRightPressed value joypad =
    { selectDirectionKeys = joypad.selectDirectionKeys
    , selectButtonKeys = joypad.selectButtonKeys
    , upPressed = joypad.upPressed
    , downPressed = joypad.downPressed
    , leftPressed = joypad.leftPressed
    , rightPressed = value
    , aPressed = joypad.aPressed
    , bPressed = joypad.bPressed
    , startPressed = joypad.startPressed
    , selectPressed = joypad.selectPressed
    , triggeredInterrupt = joypad.triggeredInterrupt
    }


setAPressed : Bool -> Joypad -> Joypad
setAPressed value joypad =
    { selectDirectionKeys = joypad.selectDirectionKeys
    , selectButtonKeys = joypad.selectButtonKeys
    , upPressed = joypad.upPressed
    , downPressed = joypad.downPressed
    , leftPressed = joypad.leftPressed
    , rightPressed = joypad.rightPressed
    , aPressed = value
    , bPressed = joypad.bPressed
    , startPressed = joypad.startPressed
    , selectPressed = joypad.selectPressed
    , triggeredInterrupt = joypad.triggeredInterrupt
    }


setBPressed : Bool -> Joypad -> Joypad
setBPressed value joypad =
    { selectDirectionKeys = joypad.selectDirectionKeys
    , selectButtonKeys = joypad.selectButtonKeys
    , upPressed = joypad.upPressed
    , downPressed = joypad.downPressed
    , leftPressed = joypad.leftPressed
    , rightPressed = joypad.rightPressed
    , aPressed = joypad.aPressed
    , bPressed = value
    , startPressed = joypad.startPressed
    , selectPressed = joypad.selectPressed
    , triggeredInterrupt = joypad.triggeredInterrupt
    }


setStartPressed : Bool -> Joypad -> Joypad
setStartPressed value joypad =
    { selectDirectionKeys = joypad.selectDirectionKeys
    , selectButtonKeys = joypad.selectButtonKeys
    , upPressed = joypad.upPressed
    , downPressed = joypad.downPressed
    , leftPressed = joypad.leftPressed
    , rightPressed = joypad.rightPressed
    , aPressed = joypad.aPressed
    , bPressed = joypad.bPressed
    , startPressed = value
    , selectPressed = joypad.selectPressed
    , triggeredInterrupt = joypad.triggeredInterrupt
    }


setSelectPressed : Bool -> Joypad -> Joypad
setSelectPressed value joypad =
    { selectDirectionKeys = joypad.selectDirectionKeys
    , selectButtonKeys = joypad.selectButtonKeys
    , upPressed = joypad.upPressed
    , downPressed = joypad.downPressed
    , leftPressed = joypad.leftPressed
    , rightPressed = joypad.rightPressed
    , aPressed = joypad.aPressed
    , bPressed = joypad.bPressed
    , startPressed = joypad.startPressed
    , selectPressed = value
    , triggeredInterrupt = joypad.triggeredInterrupt
    }



-- Utilities


conditionalBitmask : Bool -> Int -> Int
conditionalBitmask condition bitmask =
    if condition then
        bitmask

    else
        0x00



-- PPU CONSTANTS


backgroundMapWidth : Int
backgroundMapWidth =
    32


backgroundMapHeight : Int
backgroundMapHeight =
    32


tileHeight : Int
tileHeight =
    8


tileWidth : Int
tileWidth =
    8


screenHeight : Int
screenHeight =
    144


screenWidth : Int
screenWidth =
    160


cyclesPerOamSearch : Int
cyclesPerOamSearch =
    80


vBlankDurationInLines : Int
vBlankDurationInLines =
    10


cyclesPerPixelTransfer : Int
cyclesPerPixelTransfer =
    172


cyclesPerHBlank : Int
cyclesPerHBlank =
    204


cyclesPerLine : Int
cyclesPerLine =
    cyclesPerOamSearch + cyclesPerPixelTransfer + cyclesPerHBlank


cyclesPerFrame : Int
cyclesPerFrame =
    cyclesPerLine * (screenHeight + vBlankDurationInLines)



-- PPU PIXEL


{-| A tile's row of 8 pixels: two bits each, the leftmost in the highest of the 16 bits. The
screen and the lines it is drawn from are made of such pixels too, 16 to an Int.
-}
tileRow : MemoryAddress -> Int -> RAM -> Int
tileRow tileAddress lineNumber vram =
    let
        tileLineAddress =
            tileAddress + (lineNumber * 2)
    in
    Bitwise.or
        (spreadBits (ramReadWord8 vram tileLineAddress))
        (Bitwise.shiftLeftBy 1 (spreadBits (ramReadWord8 vram (tileLineAddress + 1))))


{-| A byte's bits with a 0 put before each: bit 7 goes to bit 14.
-}
spreadBits : Int -> Int
spreadBits byte =
    let
        fours =
            Bitwise.and 0x0F0F (Bitwise.or byte (Bitwise.shiftLeftBy 4 byte))

        twos =
            Bitwise.and 0x3333 (Bitwise.or fours (Bitwise.shiftLeftBy 2 fours))
    in
    Bitwise.and 0x5555 (Bitwise.or twos (Bitwise.shiftLeftBy 1 twos))


{-| A tile's row the other way round, for a flipped sprite.
-}
reversePixels : Int -> Int
reversePixels row =
    let
        halves =
            Bitwise.or (Bitwise.shiftLeftBy 8 (Bitwise.and 0xFF row)) (Bitwise.shiftRightZfBy 8 row)

        fours =
            Bitwise.or
                (Bitwise.shiftLeftBy 4 (Bitwise.and 0x0F0F halves))
                (Bitwise.and 0x0F0F (Bitwise.shiftRightZfBy 4 halves))
    in
    Bitwise.or
        (Bitwise.shiftLeftBy 2 (Bitwise.and 0x3333 fours))
        (Bitwise.and 0x3333 (Bitwise.shiftRightZfBy 2 fours))


{-| The shades a palette gives 16 pixels' colours.
-}
applyPalette : Int -> Int -> Int
applyPalette palette pixels =
    let
        low =
            Bitwise.and 0x55555555 pixels

        high =
            Bitwise.and 0x55555555 (Bitwise.shiftRightZfBy 1 pixels)

        -- Each has a 1 where a pixel has that colour, so times a shade it is that shade there.
        colour0 =
            Bitwise.and 0x55555555 (Bitwise.complement (Bitwise.or low high))

        colour1 =
            Bitwise.and low (Bitwise.complement high)

        colour2 =
            Bitwise.and high (Bitwise.complement low)

        colour3 =
            Bitwise.and low high
    in
    Bitwise.or
        (Bitwise.or
            (colour0 * Bitwise.and 3 palette)
            (colour1 * Bitwise.and 3 (Bitwise.shiftRightZfBy 2 palette))
        )
        (Bitwise.or
            (colour2 * Bitwise.and 3 (Bitwise.shiftRightZfBy 4 palette))
            (colour3 * Bitwise.and 3 (Bitwise.shiftRightZfBy 6 palette))
        )


{-| Both bits of each pixel that has its low bit set.
-}
wholePixels : Int -> Int
wholePixels bits =
    let
        low =
            Bitwise.and 0x55555555 bits
    in
    Bitwise.or low (Bitwise.shiftLeftBy 1 low)



-- PPU GAMEBOYSCREEN


type GameBoyScreen
    = GameBoyScreen (List Int) Int Int


screenEmpty : GameBoyScreen
screenEmpty =
    GameBoyScreen [] 0 0x00


{-| Adds a line, 16 pixels to a word. A line is 160 pixels, so the screen is always at a
whole word.
-}
pushWords : List Int -> GameBoyScreen -> GameBoyScreen
pushWords words (GameBoyScreen batchedPixels pixelsInBuffer buffer) =
    GameBoyScreen (List.foldl (::) batchedPixels words) pixelsInBuffer buffer


serializePixelBatches : GameBoyScreen -> List Int
serializePixelBatches (GameBoyScreen batchedPixels pixelsInBuffer buffer) =
    let
        resultAfterFlushing =
            if pixelsInBuffer /= 0 then
                Bitwise.shiftLeftBy (16 - pixelsInBuffer * 2) buffer :: batchedPixels

            else
                batchedPixels
    in
    List.reverse resultAfterFlushing



-- PPU TYPES


type alias Sprite =
    { y : Int
    , x : Int
    , tileId : Int
    , flags : Int
    }


type alias PPU =
    { mode : Mode
    , vram : RAM
    , line : Int
    , lineCompare : Int
    , scrollX : Int
    , scrollY : Int
    , windowX : Int
    , windowY : Int
    , lcdc : Int
    , sprites : Array Sprite
    , screen : GameBoyScreen
    , lastCompleteFrame : Maybe GameBoyScreen
    , cyclesSinceLastCompleteFrame : Int
    , backgroundPalette : Int
    , objectPalette0 : Int
    , objectPalette1 : Int
    , triggeredInterrupt : PPUInterrupt
    , lcdStatus : Int

    {-
       We omit every other frame to increase emulation performance. Omitted frames are still emulated, but no pixels will be
       produced - speeding up the emulation at the cost of halved refresh rate (30fps). Omitted frames will use the same pixels as the
       previous frame.
    -}
    , omitFrame : Bool
    }


type Mode
    = OamSearch
    | PixelTransfer
    | HBlank
    | VBlank


type PPUInterrupt
    = VBlankInterrupt
    | HBlankInterrupt
    | LineCompareInterrupt
    | OamInterrupt
    | NoInterrupt



-- Performance Optimized Setters


parseSprites : Array Int -> Array Sprite -> Array Sprite
parseSprites objectAttributeMemory acc =
    if Array.isEmpty objectAttributeMemory then
        acc

    else
        let
            parsedSprite =
                Maybe.map4 Sprite
                    (Array.get 0 objectAttributeMemory)
                    (Array.get 1 objectAttributeMemory)
                    (Array.get 2 objectAttributeMemory)
                    (Array.get 3 objectAttributeMemory)
        in
        case parsedSprite of
            Just sprite ->
                parseSprites
                    (Array.slice 4 (Array.length objectAttributeMemory) objectAttributeMemory)
                    (Array.push sprite acc)

            Nothing ->
                acc


setSprites : Array Sprite -> PPU -> PPU
setSprites value ppu =
    { mode = ppu.mode
    , vram = ppu.vram
    , line = ppu.line
    , lineCompare = ppu.lineCompare
    , scrollX = ppu.scrollX
    , scrollY = ppu.scrollY
    , windowX = ppu.windowX
    , windowY = ppu.windowY
    , sprites = value
    , lcdc = ppu.lcdc
    , lcdStatus = ppu.lcdStatus
    , backgroundPalette = ppu.backgroundPalette
    , objectPalette0 = ppu.objectPalette0
    , objectPalette1 = ppu.objectPalette1
    , screen = ppu.screen
    , lastCompleteFrame = ppu.lastCompleteFrame
    , cyclesSinceLastCompleteFrame = ppu.cyclesSinceLastCompleteFrame
    , triggeredInterrupt = ppu.triggeredInterrupt
    , omitFrame = ppu.omitFrame
    }


setOamRam : Array Int -> PPU -> PPU
setOamRam value ppu =
    { mode = ppu.mode
    , vram = ppu.vram
    , line = ppu.line
    , lineCompare = ppu.lineCompare
    , scrollX = ppu.scrollX
    , scrollY = ppu.scrollY
    , windowX = ppu.windowX
    , windowY = ppu.windowY
    , sprites = parseSprites value Array.empty
    , lcdc = ppu.lcdc
    , lcdStatus = ppu.lcdStatus
    , backgroundPalette = ppu.backgroundPalette
    , objectPalette0 = ppu.objectPalette0
    , objectPalette1 = ppu.objectPalette1
    , screen = ppu.screen
    , lastCompleteFrame = ppu.lastCompleteFrame
    , cyclesSinceLastCompleteFrame = ppu.cyclesSinceLastCompleteFrame
    , triggeredInterrupt = ppu.triggeredInterrupt
    , omitFrame = ppu.omitFrame
    }


setVram : RAM -> PPU -> PPU
setVram value ppu =
    { mode = ppu.mode
    , vram = value
    , line = ppu.line
    , lineCompare = ppu.lineCompare
    , scrollX = ppu.scrollX
    , scrollY = ppu.scrollY
    , windowX = ppu.windowX
    , windowY = ppu.windowY
    , sprites = ppu.sprites
    , lcdc = ppu.lcdc
    , lcdStatus = ppu.lcdStatus
    , backgroundPalette = ppu.backgroundPalette
    , objectPalette0 = ppu.objectPalette0
    , objectPalette1 = ppu.objectPalette1
    , screen = ppu.screen
    , lastCompleteFrame = ppu.lastCompleteFrame
    , cyclesSinceLastCompleteFrame = ppu.cyclesSinceLastCompleteFrame
    , triggeredInterrupt = ppu.triggeredInterrupt
    , omitFrame = ppu.omitFrame
    }


setLcdc : Int -> PPU -> PPU
setLcdc value ppu =
    { mode = ppu.mode
    , vram = ppu.vram
    , line = ppu.line
    , lineCompare = ppu.lineCompare
    , scrollX = ppu.scrollX
    , scrollY = ppu.scrollY
    , windowX = ppu.windowX
    , windowY = ppu.windowY
    , sprites = ppu.sprites
    , lcdc = value
    , lcdStatus = ppu.lcdStatus
    , backgroundPalette = ppu.backgroundPalette
    , objectPalette0 = ppu.objectPalette0
    , objectPalette1 = ppu.objectPalette1
    , screen = ppu.screen
    , lastCompleteFrame = ppu.lastCompleteFrame
    , cyclesSinceLastCompleteFrame = ppu.cyclesSinceLastCompleteFrame
    , triggeredInterrupt = ppu.triggeredInterrupt
    , omitFrame = ppu.omitFrame
    }


setLcdStatus : Int -> PPU -> PPU
setLcdStatus value ppu =
    { mode = ppu.mode
    , vram = ppu.vram
    , line = ppu.line
    , lineCompare = ppu.lineCompare
    , scrollX = ppu.scrollX
    , scrollY = ppu.scrollY
    , windowX = ppu.windowX
    , windowY = ppu.windowY
    , sprites = ppu.sprites
    , lcdc = ppu.lcdc
    , lcdStatus = value
    , backgroundPalette = ppu.backgroundPalette
    , objectPalette0 = ppu.objectPalette0
    , objectPalette1 = ppu.objectPalette1
    , screen = ppu.screen
    , lastCompleteFrame = ppu.lastCompleteFrame
    , cyclesSinceLastCompleteFrame = ppu.cyclesSinceLastCompleteFrame
    , triggeredInterrupt = ppu.triggeredInterrupt
    , omitFrame = ppu.omitFrame
    }


setScrollX : Int -> PPU -> PPU
setScrollX value ppu =
    { mode = ppu.mode
    , vram = ppu.vram
    , line = ppu.line
    , lineCompare = ppu.lineCompare
    , scrollX = value
    , scrollY = ppu.scrollY
    , windowX = ppu.windowX
    , windowY = ppu.windowY
    , sprites = ppu.sprites
    , lcdc = ppu.lcdc
    , lcdStatus = ppu.lcdStatus
    , backgroundPalette = ppu.backgroundPalette
    , objectPalette0 = ppu.objectPalette0
    , objectPalette1 = ppu.objectPalette1
    , screen = ppu.screen
    , lastCompleteFrame = ppu.lastCompleteFrame
    , cyclesSinceLastCompleteFrame = ppu.cyclesSinceLastCompleteFrame
    , triggeredInterrupt = ppu.triggeredInterrupt
    , omitFrame = ppu.omitFrame
    }


setScrollY : Int -> PPU -> PPU
setScrollY value ppu =
    { mode = ppu.mode
    , vram = ppu.vram
    , line = ppu.line
    , lineCompare = ppu.lineCompare
    , scrollX = ppu.scrollX
    , scrollY = value
    , windowX = ppu.windowX
    , windowY = ppu.windowY
    , sprites = ppu.sprites
    , lcdc = ppu.lcdc
    , lcdStatus = ppu.lcdStatus
    , backgroundPalette = ppu.backgroundPalette
    , objectPalette0 = ppu.objectPalette0
    , objectPalette1 = ppu.objectPalette1
    , screen = ppu.screen
    , lastCompleteFrame = ppu.lastCompleteFrame
    , cyclesSinceLastCompleteFrame = ppu.cyclesSinceLastCompleteFrame
    , triggeredInterrupt = ppu.triggeredInterrupt
    , omitFrame = ppu.omitFrame
    }


setWindowX : Int -> PPU -> PPU
setWindowX value ppu =
    { mode = ppu.mode
    , vram = ppu.vram
    , line = ppu.line
    , lineCompare = ppu.lineCompare
    , scrollX = ppu.scrollX
    , scrollY = ppu.scrollY
    , windowX = value
    , windowY = ppu.windowY
    , sprites = ppu.sprites
    , lcdc = ppu.lcdc
    , lcdStatus = ppu.lcdStatus
    , backgroundPalette = ppu.backgroundPalette
    , objectPalette0 = ppu.objectPalette0
    , objectPalette1 = ppu.objectPalette1
    , screen = ppu.screen
    , lastCompleteFrame = ppu.lastCompleteFrame
    , cyclesSinceLastCompleteFrame = ppu.cyclesSinceLastCompleteFrame
    , triggeredInterrupt = ppu.triggeredInterrupt
    , omitFrame = ppu.omitFrame
    }


setWindowY : Int -> PPU -> PPU
setWindowY value ppu =
    { mode = ppu.mode
    , vram = ppu.vram
    , line = ppu.line
    , lineCompare = ppu.lineCompare
    , scrollX = ppu.scrollX
    , scrollY = ppu.scrollY
    , windowX = ppu.windowX
    , windowY = value
    , sprites = ppu.sprites
    , lcdc = ppu.lcdc
    , lcdStatus = ppu.lcdStatus
    , backgroundPalette = ppu.backgroundPalette
    , objectPalette0 = ppu.objectPalette0
    , objectPalette1 = ppu.objectPalette1
    , screen = ppu.screen
    , lastCompleteFrame = ppu.lastCompleteFrame
    , cyclesSinceLastCompleteFrame = ppu.cyclesSinceLastCompleteFrame
    , triggeredInterrupt = ppu.triggeredInterrupt
    , omitFrame = ppu.omitFrame
    }


setLineCompare : Int -> PPU -> PPU
setLineCompare value ppu =
    { mode = ppu.mode
    , vram = ppu.vram
    , line = ppu.line
    , lineCompare = value
    , scrollX = ppu.scrollX
    , scrollY = ppu.scrollY
    , windowX = ppu.windowX
    , windowY = ppu.windowY
    , sprites = ppu.sprites
    , lcdc = ppu.lcdc
    , lcdStatus = ppu.lcdStatus
    , backgroundPalette = ppu.backgroundPalette
    , objectPalette0 = ppu.objectPalette0
    , objectPalette1 = ppu.objectPalette1
    , screen = ppu.screen
    , lastCompleteFrame = ppu.lastCompleteFrame
    , cyclesSinceLastCompleteFrame = ppu.cyclesSinceLastCompleteFrame
    , triggeredInterrupt = ppu.triggeredInterrupt
    , omitFrame = ppu.omitFrame
    }


setBackgroundPalette : Int -> PPU -> PPU
setBackgroundPalette value ppu =
    { mode = ppu.mode
    , vram = ppu.vram
    , line = ppu.line
    , lineCompare = ppu.lineCompare
    , scrollX = ppu.scrollX
    , scrollY = ppu.scrollY
    , windowX = ppu.windowX
    , windowY = ppu.windowY
    , sprites = ppu.sprites
    , lcdc = ppu.lcdc
    , lcdStatus = ppu.lcdStatus
    , backgroundPalette = value
    , objectPalette0 = ppu.objectPalette0
    , objectPalette1 = ppu.objectPalette1
    , screen = ppu.screen
    , lastCompleteFrame = ppu.lastCompleteFrame
    , cyclesSinceLastCompleteFrame = ppu.cyclesSinceLastCompleteFrame
    , triggeredInterrupt = ppu.triggeredInterrupt
    , omitFrame = ppu.omitFrame
    }


setObjectPalette0 : Int -> PPU -> PPU
setObjectPalette0 value ppu =
    { mode = ppu.mode
    , vram = ppu.vram
    , line = ppu.line
    , lineCompare = ppu.lineCompare
    , scrollX = ppu.scrollX
    , scrollY = ppu.scrollY
    , windowX = ppu.windowX
    , windowY = ppu.windowY
    , sprites = ppu.sprites
    , lcdc = ppu.lcdc
    , lcdStatus = ppu.lcdStatus
    , backgroundPalette = ppu.backgroundPalette
    , objectPalette0 = value
    , objectPalette1 = ppu.objectPalette1
    , screen = ppu.screen
    , lastCompleteFrame = ppu.lastCompleteFrame
    , cyclesSinceLastCompleteFrame = ppu.cyclesSinceLastCompleteFrame
    , triggeredInterrupt = ppu.triggeredInterrupt
    , omitFrame = ppu.omitFrame
    }


setObjectPalette1 : Int -> PPU -> PPU
setObjectPalette1 value ppu =
    { mode = ppu.mode
    , vram = ppu.vram
    , line = ppu.line
    , lineCompare = ppu.lineCompare
    , scrollX = ppu.scrollX
    , scrollY = ppu.scrollY
    , windowX = ppu.windowX
    , windowY = ppu.windowY
    , sprites = ppu.sprites
    , lcdc = ppu.lcdc
    , lcdStatus = ppu.lcdStatus
    , backgroundPalette = ppu.backgroundPalette
    , objectPalette0 = ppu.objectPalette0
    , objectPalette1 = value
    , screen = ppu.screen
    , lastCompleteFrame = ppu.lastCompleteFrame
    , cyclesSinceLastCompleteFrame = ppu.cyclesSinceLastCompleteFrame
    , triggeredInterrupt = ppu.triggeredInterrupt
    , omitFrame = ppu.omitFrame
    }


setVBlankData : Maybe GameBoyScreen -> GameBoyScreen -> Bool -> PPUInterrupt -> PPU -> PPU
setVBlankData lastCompleteFrame screen omitFrame triggeredInterrupt ppu =
    { mode = ppu.mode
    , vram = ppu.vram
    , line = ppu.line
    , lineCompare = ppu.lineCompare
    , scrollX = ppu.scrollX
    , scrollY = ppu.scrollY
    , windowX = ppu.windowX
    , windowY = ppu.windowY
    , sprites = ppu.sprites
    , lcdc = ppu.lcdc
    , lcdStatus = ppu.lcdStatus
    , backgroundPalette = ppu.backgroundPalette
    , objectPalette0 = ppu.objectPalette0
    , objectPalette1 = ppu.objectPalette1
    , screen = screen
    , lastCompleteFrame = lastCompleteFrame
    , cyclesSinceLastCompleteFrame = ppu.cyclesSinceLastCompleteFrame
    , triggeredInterrupt = triggeredInterrupt
    , omitFrame = omitFrame
    }


setEmulateData : Mode -> Int -> Int -> Int -> PPUInterrupt -> PPU -> PPU
setEmulateData currentMode currentLine lcdStatus cyclesSinceLastCompleteFrame interrupt ppu =
    { mode = currentMode
    , vram = ppu.vram
    , line = currentLine
    , lineCompare = ppu.lineCompare
    , scrollX = ppu.scrollX
    , scrollY = ppu.scrollY
    , windowX = ppu.windowX
    , windowY = ppu.windowY
    , sprites = ppu.sprites
    , lcdc = ppu.lcdc
    , lcdStatus = lcdStatus
    , backgroundPalette = ppu.backgroundPalette
    , objectPalette0 = ppu.objectPalette0
    , objectPalette1 = ppu.objectPalette1
    , screen = ppu.screen
    , lastCompleteFrame = ppu.lastCompleteFrame
    , cyclesSinceLastCompleteFrame = cyclesSinceLastCompleteFrame
    , triggeredInterrupt = interrupt
    , omitFrame = ppu.omitFrame
    }


setScreen : GameBoyScreen -> PPU -> PPU
setScreen screen ppu =
    { mode = ppu.mode
    , vram = ppu.vram
    , line = ppu.line
    , lineCompare = ppu.lineCompare
    , scrollX = ppu.scrollX
    , scrollY = ppu.scrollY
    , windowX = ppu.windowX
    , windowY = ppu.windowY
    , sprites = ppu.sprites
    , lcdc = ppu.lcdc
    , lcdStatus = ppu.lcdStatus
    , backgroundPalette = ppu.backgroundPalette
    , objectPalette0 = ppu.objectPalette0
    , objectPalette1 = ppu.objectPalette1
    , screen = screen
    , lastCompleteFrame = ppu.lastCompleteFrame
    , cyclesSinceLastCompleteFrame = ppu.cyclesSinceLastCompleteFrame
    , triggeredInterrupt = ppu.triggeredInterrupt
    , omitFrame = ppu.omitFrame
    }


setLastCompleteFrame : Maybe GameBoyScreen -> PPU -> PPU
setLastCompleteFrame lastCompleteFrame ppu =
    { mode = ppu.mode
    , vram = ppu.vram
    , line = ppu.line
    , lineCompare = ppu.lineCompare
    , scrollX = ppu.scrollX
    , scrollY = ppu.scrollY
    , windowX = ppu.windowX
    , windowY = ppu.windowY
    , sprites = ppu.sprites
    , lcdc = ppu.lcdc
    , lcdStatus = ppu.lcdStatus
    , backgroundPalette = ppu.backgroundPalette
    , objectPalette0 = ppu.objectPalette0
    , objectPalette1 = ppu.objectPalette1
    , screen = ppu.screen
    , lastCompleteFrame = lastCompleteFrame
    , cyclesSinceLastCompleteFrame = ppu.cyclesSinceLastCompleteFrame
    , triggeredInterrupt = ppu.triggeredInterrupt
    , omitFrame = ppu.omitFrame
    }



-- PPU LINEDRAWING


drawLine : Int -> PPU -> PPU
drawLine screenY ({ backgroundPalette, objectPalette0, objectPalette1, screen, scrollY, scrollX, windowX, windowY, sprites, lcdc, vram } as ppu) =
    let
        spriteHeight =
            if Bitwise.and bit2Mask lcdc == bit2Mask then
                16

            else
                8

        background =
            viewportBackgroundLine screenY scrollY scrollX windowX windowY lcdc vram

        minY =
            (17 - spriteHeight) + screenY

        maxY =
            screenY + 16

        visibleSprites =
            Array.filter (\sprite -> sprite.y >= minY && sprite.y <= maxY) sprites

        line =
            if Array.isEmpty visibleSprites then
                List.map (applyPalette backgroundPalette) background

            else
                let
                    backgroundWords =
                        Array.fromList background

                    layer =
                        Array.foldl
                            (addSprite screenY vram spriteHeight objectPalette0 objectPalette1 backgroundWords)
                            { shades = Array.repeat (Array.length backgroundWords) 0
                            , covered = Array.repeat (Array.length backgroundWords) 0
                            }
                            visibleSprites
                in
                List.indexedMap
                    (\index word ->
                        Bitwise.or
                            (Bitwise.and
                                (applyPalette backgroundPalette word)
                                (Bitwise.complement (Maybe.withDefault 0 (Array.get index layer.covered)))
                            )
                            (Maybe.withDefault 0 (Array.get index layer.shades))
                    )
                    background
    in
    setScreen (pushWords line screen) ppu


{-| A line's sprite pixels, 16 to a word: their shades, and where there are any.
-}
type alias SpriteLayer =
    { shades : Array Int, covered : Array Int }


{-| Words of background and window pixels as they are put together: the pixels not yet a
whole word, how many they are, and the words so far, the last first.
-}
type alias LineWords =
    { buffer : Int, count : Int, words : List Int }


{-| Adds `remaining` pixels from a row of a tile map, starting `skip` pixels into the tile at
`tileColumn`. `tiles` is how many tiles they come from.
-}
addTiles : Int -> MemoryAddress -> Int -> Int -> Int -> Int -> Int -> RAM -> Int -> Int -> List Int -> LineWords
addTiles tiles rowAddress tileColumn tileLine skip remaining lcdc vram buffer count words =
    if tiles <= 0 then
        { buffer = buffer, count = count, words = words }

    else
        let
            tileId =
                ramReadWord8 vram (rowAddress + remainderBy backgroundMapWidth tileColumn)

            tileDataAddress =
                if Bitwise.and bit4Mask lcdc == bit4Mask then
                    tileId * 16

                else
                    0x0800 + ((byteToSignedInt tileId + 128) * 16)

            -- The pixels from `skip` on, in the highest of the 16 bits.
            pixels =
                Bitwise.and 0xFFFF (Bitwise.shiftLeftBy (skip * 2) (tileRow tileDataAddress tileLine vram))

            amount =
                min (tileWidth - skip) remaining

            space =
                16 - count
        in
        if amount < space then
            addTiles (tiles - 1)
                rowAddress
                (tileColumn + 1)
                tileLine
                0
                (remaining - amount)
                lcdc
                vram
                (Bitwise.or (Bitwise.shiftLeftBy (2 * amount) buffer) (Bitwise.shiftRightZfBy (16 - 2 * amount) pixels))
                (count + amount)
                words

        else
            let
                word =
                    Bitwise.or (Bitwise.shiftLeftBy (2 * space) buffer) (Bitwise.shiftRightZfBy (16 - 2 * space) pixels)

                left =
                    amount - space
            in
            addTiles (tiles - 1)
                rowAddress
                (tileColumn + 1)
                tileLine
                0
                (remaining - amount)
                lcdc
                vram
                (Bitwise.and (Bitwise.shiftLeftBy (2 * left) 1 - 1) (Bitwise.shiftRightZfBy (16 - 2 * amount) pixels))
                left
                (word :: words)


{-| Adds an amount of pixels, starting from the given coordinate, from a background map. Windows are technically exactly the same as backgrounds,
so this function can be used for both getting pixels from the background or the window map.
-}
backgroundPixels : Int -> Int -> Int -> Int -> MemoryAddress -> RAM -> LineWords -> LineWords
backgroundPixels mapY mapX pixelAmount lcdc mapAddress videoRam line =
    let
        skippedPixels =
            remainderBy tileWidth mapX

        -- Enough for the pixels after the skipped ones, rounded up to whole tiles.
        tileAmount =
            if pixelAmount <= 0 then
                0

            else
                (skippedPixels + pixelAmount + tileWidth - 1) // tileWidth
    in
    addTiles tileAmount
        (mapAddress + (mapY // tileHeight) * backgroundMapWidth)
        (mapX // tileWidth)
        (remainderBy tileHeight mapY)
        skippedPixels
        pixelAmount
        lcdc
        videoRam
        line.buffer
        line.count
        line.words


{-| Reads a whole line of pixels from the background map (and referenced tiles) for the given screen line and screen scroll offsets.
-}
viewportBackgroundLine : Int -> Int -> Int -> Int -> Int -> Int -> RAM -> List Int
viewportBackgroundLine screenY scrollY scrollX windowX windowY lcdc vram =
    let
        -- LCDC Data extraction
        backgroundMapMemoryOffset =
            if Bitwise.and bit3Mask lcdc == bit3Mask then
                0x1C00

            else
                0x1800

        windowMapMemoryOffset =
            if Bitwise.and bit6Mask lcdc == bit6Mask then
                0x1C00

            else
                0x1800

        windowEnabled =
            Bitwise.and bit5Mask lcdc == bit5Mask

        windowInLine =
            windowEnabled && screenY >= windowY

        -- Where on the screen the window starts: at screenWidth or past it, it is out of sight.
        windowScreenX =
            clamp 0 screenWidth (windowX - 7)

        -- How much of the window is left of the screen.
        windowOffsetX =
            max 0 (7 - windowX)

        backgroundMapY =
            remainderBy (backgroundMapHeight * tileHeight) (screenY + scrollY)

        requiredBackgroundPixels =
            if windowInLine then
                windowScreenX

            else
                screenWidth

        requiredWindowPixels =
            if windowInLine then
                screenWidth - windowScreenX

            else
                0

        background =
            backgroundPixels
                backgroundMapY
                scrollX
                requiredBackgroundPixels
                lcdc
                backgroundMapMemoryOffset
                vram
                { buffer = 0, count = 0, words = [] }

        wholeLine =
            if requiredWindowPixels > 0 then
                backgroundPixels
                    (screenY - windowY)
                    windowOffsetX
                    requiredWindowPixels
                    lcdc
                    windowMapMemoryOffset
                    vram
                    background

            else
                background
    in
    List.reverse wholeLine.words


{-| Adds pixel data of an spite into the line's sprite pixels. This function will not validate if the sprite is actually visible in the given line and might
read garbage data from unrelated memory or other tiles and render it! This is useful for 8x16 sprites as, in that we case, we want to read into the next tile.

A sprite 16 pixels high is a pair of tiles, an even one and the one after it. The hardware
ignores its tile number's lowest bit, and games count on it (Link's Awakening marks Link's
room on the dungeon map with tile 0x3F, to get the dot in tile 0x3E).

-}
addSprite : Int -> RAM -> Int -> Int -> Int -> Array Int -> Sprite -> SpriteLayer -> SpriteLayer
addSprite screenY videoRam spriteHeight objectPalette0 objectPalette1 background sprite layer =
    let
        normalizedY =
            sprite.y - 16

        normalizedX =
            sprite.x - 8

        palette =
            if Bitwise.and bit4Mask sprite.flags == bit4Mask then
                objectPalette1

            else
                objectPalette0

        flipX =
            Bitwise.and bit5Mask sprite.flags == bit5Mask

        flipY =
            Bitwise.and bit6Mask sprite.flags == bit6Mask

        behindBackground =
            Bitwise.and bit7Mask sprite.flags == bit7Mask

        line =
            if flipY then
                (spriteHeight - 1) - (screenY - normalizedY)

            else
                screenY - normalizedY

        firstTile =
            if spriteHeight == 16 then
                Bitwise.and 0xFE sprite.tileId

            else
                sprite.tileId

        row =
            tileRow (firstTile * 16) line videoRam

        -- The word its leftmost pixel is in (-1 when it sticks out to the left), and where.
        word =
            (normalizedX + 16) // 16 - 1

        offset =
            normalizedX - 16 * word

        aligned =
            Bitwise.shiftLeftBy 16
                (if flipX then
                    reversePixels row

                 else
                    row
                )

        first =
            addSpritePixels behindBackground palette background word (Bitwise.shiftRightZfBy (2 * offset) aligned) layer
    in
    if offset > 8 then
        addSpritePixels
            behindBackground
            palette
            background
            (word + 1)
            (Bitwise.shiftLeftBy (2 * (16 - offset)) aligned)
            first

    else
        first


{-| Puts a sprite's pixels of one word of the line where they show: not where its colour is
0, nor over an earlier sprite, nor, if it is behind the background, over another colour than 0.
-}
addSpritePixels : Bool -> Int -> Array Int -> Int -> Int -> SpriteLayer -> SpriteLayer
addSpritePixels behindBackground palette background index pixels layer =
    case Array.get index background of
        Just word ->
            let
                covered =
                    Maybe.withDefault 0 (Array.get index layer.covered)

                opaque =
                    wholePixels (Bitwise.or pixels (Bitwise.shiftRightZfBy 1 pixels))

                inFront =
                    if behindBackground then
                        wholePixels (Bitwise.complement (Bitwise.or word (Bitwise.shiftRightZfBy 1 word)))

                    else
                        0xFFFFFFFF

                shown =
                    Bitwise.and inFront (Bitwise.and opaque (Bitwise.complement covered))
            in
            if shown == 0 then
                layer

            else
                { shades =
                    Array.set index
                        (Bitwise.or
                            (Maybe.withDefault 0 (Array.get index layer.shades))
                            (Bitwise.and shown (applyPalette palette pixels))
                        )
                        layer.shades
                , covered = Array.set index (Bitwise.or covered shown) layer.covered
                }

        Nothing ->
            -- Off the screen.
            layer



-- PPU


ppuInit : PPU
ppuInit =
    { mode = VBlank
    , vram = initZero 0x2000
    , line = 0
    , lineCompare = 0
    , scrollX = 0
    , scrollY = 0
    , windowX = 0
    , windowY = 0
    , sprites = Array.empty
    , lcdc = 0x91
    , lcdStatus = 0x80
    , backgroundPalette = 0xE4
    , objectPalette0 = 0xFF
    , objectPalette1 = 0xFF
    , screen = screenEmpty
    , lastCompleteFrame = Nothing
    , cyclesSinceLastCompleteFrame = 0
    , triggeredInterrupt = NoInterrupt
    , omitFrame = False
    }


getLastCompleteFrame : PPU -> ( PPU, Maybe GameBoyScreen )
getLastCompleteFrame ppu =
    case ppu.lastCompleteFrame of
        Just a ->
            ( setLastCompleteFrame Nothing ppu, Just a )

        Nothing ->
            ( ppu, Nothing )



-- Register Reads


readLCDC : PPU -> Int
readLCDC =
    .lcdc


readLCDStatus : PPU -> Int
readLCDStatus =
    .lcdStatus


readScrollX : PPU -> Int
readScrollX =
    .scrollX


readScrollY : PPU -> Int
readScrollY =
    .scrollY


readWindowX : PPU -> Int
readWindowX =
    .windowX


readWindowY : PPU -> Int
readWindowY =
    .windowY


readLY : PPU -> Int
readLY =
    .line


readLYC : PPU -> Int
readLYC =
    .lineCompare


readObjectPalette0 : PPU -> Int
readObjectPalette0 =
    .objectPalette0


readObjectPalette1 : PPU -> Int
readObjectPalette1 =
    .objectPalette1


readBackgroundPalette : PPU -> Int
readBackgroundPalette =
    .backgroundPalette



-- RAM Reads


readVRAM : PPU -> MemoryAddress -> Int
readVRAM { vram } address =
    ramReadWord8 vram address


readOamRam : PPU -> MemoryAddress -> Int
readOamRam ppu address =
    let
        spriteIndex =
            address // 4

        maybeSprite =
            Array.get spriteIndex ppu.sprites
    in
    case maybeSprite of
        Just sprite ->
            case remainderBy 4 address of
                0 ->
                    sprite.y

                1 ->
                    sprite.x

                2 ->
                    sprite.tileId

                _ ->
                    sprite.flags

        Nothing ->
            0xFF



-- Register Writes


writeLCDC : Int -> PPU -> PPU
writeLCDC =
    setLcdc


writeLCDStatus : Int -> PPU -> PPU
writeLCDStatus =
    setLcdStatus


writeScrollX : Int -> PPU -> PPU
writeScrollX =
    setScrollX


writeScrollY : Int -> PPU -> PPU
writeScrollY =
    setScrollY


writeWindowX : Int -> PPU -> PPU
writeWindowX =
    setWindowX


writeWindowY : Int -> PPU -> PPU
writeWindowY =
    setWindowY


writeLY : Int -> PPU -> PPU
writeLY _ ppu =
    -- Implement me
    ppu


writeLYC : Int -> PPU -> PPU
writeLYC =
    setLineCompare


writeBackgroundPalette : Int -> PPU -> PPU
writeBackgroundPalette =
    setBackgroundPalette


writeObjectPalette0 : Int -> PPU -> PPU
writeObjectPalette0 =
    setObjectPalette0


writeObjectPalette1 : Int -> PPU -> PPU
writeObjectPalette1 =
    setObjectPalette1



-- RAM Writes


writeVRAM : MemoryAddress -> Int -> PPU -> PPU
writeVRAM address value ppu =
    setVram (ramWriteWord8 address value ppu.vram) ppu


writeOAMRam : MemoryAddress -> Int -> PPU -> PPU
writeOAMRam address value ppu =
    let
        spriteIndex =
            address // 4

        maybeSprite =
            Array.get spriteIndex ppu.sprites
    in
    case maybeSprite of
        Just sprite ->
            let
                updatedSprite =
                    case remainderBy 4 address of
                        0 ->
                            { y = value, x = sprite.x, tileId = sprite.tileId, flags = sprite.flags }

                        1 ->
                            { y = sprite.y, x = value, tileId = sprite.tileId, flags = sprite.flags }

                        2 ->
                            { y = sprite.y, x = sprite.x, tileId = value, flags = sprite.flags }

                        _ ->
                            { y = sprite.y, x = sprite.x, tileId = sprite.tileId, flags = value }

                updatedSprites =
                    Array.set spriteIndex updatedSprite ppu.sprites
            in
            setSprites updatedSprites ppu

        Nothing ->
            ppu


replaceOAMRam : Array Int -> PPU -> PPU
replaceOAMRam bytes ppu =
    if Array.length bytes == (40 * 4) then
        setOamRam bytes ppu

    else
        ppu



-- Emulation


ppuLcdStatus : Mode -> Int -> Int -> Int -> Int
ppuLcdStatus mode line lineCompare previousLcdStatus =
    let
        modeBits =
            case mode of
                HBlank ->
                    0x00

                VBlank ->
                    0x01

                OamSearch ->
                    0x02

                PixelTransfer ->
                    0x03

        coincidenceBits =
            if line == lineCompare then
                0x04

            else
                0x00
    in
    -- 0x78 == 0b11111000, keeping all interrupt control bits
    Bitwise.and previousLcdStatus 0x78
        + modeBits
        + coincidenceBits


ppuEmulate : Int -> PPU -> PPU
ppuEmulate cycles ppu =
    let
        lastEmulatedCycle =
            ppu.cyclesSinceLastCompleteFrame + cycles

        cyclesSinceLastCompleteLine =
            remainderBy cyclesPerLine lastEmulatedCycle

        updatedLine =
            lastEmulatedCycle // cyclesPerLine

        updatedMode =
            if updatedLine > (screenHeight + vBlankDurationInLines) then
                OamSearch

            else if updatedLine >= screenHeight then
                VBlank

            else if cyclesSinceLastCompleteLine < cyclesPerOamSearch then
                OamSearch

            else if cyclesSinceLastCompleteLine < cyclesPerPixelTransfer then
                PixelTransfer

            else
                HBlank
    in
    -- Mode and line did not change, we can just update essential fields and skip some work, gaining some performance.
    if updatedMode == ppu.mode && updatedLine == ppu.line then
        { mode = updatedMode
        , vram = ppu.vram
        , line = updatedLine
        , lineCompare = ppu.lineCompare
        , scrollX = ppu.scrollX
        , scrollY = ppu.scrollY
        , windowX = ppu.windowX
        , windowY = ppu.windowY
        , sprites = ppu.sprites
        , lcdc = ppu.lcdc
        , lcdStatus = ppu.lcdStatus
        , backgroundPalette = ppu.backgroundPalette
        , objectPalette0 = ppu.objectPalette0
        , objectPalette1 = ppu.objectPalette1
        , screen = ppu.screen
        , lastCompleteFrame = ppu.lastCompleteFrame
        , cyclesSinceLastCompleteFrame = lastEmulatedCycle
        , triggeredInterrupt = NoInterrupt
        , omitFrame = ppu.omitFrame
        }

    else
        -- If the mode or line changes, we need to check for possible interrupts, updating LCDSTAT and/or drawing pixels.
        let
            hBlankInterruptEnabled =
                Bitwise.and ppu.lcdStatus bit3Mask == bit3Mask

            oamInterruptEnabled =
                Bitwise.and ppu.lcdStatus bit5Mask == bit5Mask

            lineCompareInterruptEnabled =
                Bitwise.and ppu.lcdStatus bit6Mask == bit6Mask

            interrupt =
                if hBlankInterruptEnabled && updatedMode == HBlank && ppu.mode /= updatedMode then
                    HBlankInterrupt

                else if lineCompareInterruptEnabled && updatedLine == ppu.lineCompare && ppu.line /= updatedLine then
                    LineCompareInterrupt

                else if oamInterruptEnabled && updatedMode == OamSearch && ppu.mode /= updatedMode then
                    OamInterrupt

                else
                    NoInterrupt

            modeChangeEffect =
                if ppu.mode == PixelTransfer && updatedMode == HBlank && not ppu.omitFrame then
                    drawLine updatedLine

                else if ppu.mode == HBlank && updatedMode == VBlank then
                    if ppu.omitFrame then
                        setVBlankData Nothing screenEmpty False VBlankInterrupt

                    else
                        setVBlankData (Just ppu.screen) screenEmpty True VBlankInterrupt

                else
                    identity
        in
        ppu
            |> setEmulateData
                updatedMode
                updatedLine
                (ppuLcdStatus updatedMode updatedLine ppu.lineCompare ppu.lcdStatus)
                (remainderBy cyclesPerFrame lastEmulatedCycle)
                interrupt
            |> modeChangeEffect


{-| Cycles until the PPU's line or mode changes, which is when it draws and asks for
interrupts.
-}
ppuCyclesToNextEvent : PPU -> Int
ppuCyclesToNextEvent ppu =
    let
        inLine =
            remainderBy cyclesPerLine ppu.cyclesSinceLastCompleteFrame
    in
    if ppu.line >= screenHeight + vBlankDurationInLines then
        -- The frame is over: the next instruction starts the first line.
        0

    else if ppu.line >= screenHeight then
        cyclesPerLine - inLine

    else if inLine < cyclesPerOamSearch then
        cyclesPerOamSearch - inLine

    else if inLine < cyclesPerPixelTransfer then
        cyclesPerPixelTransfer - inLine

    else
        cyclesPerLine - inLine



-- TIMER


type alias Timer =
    { divider : Int
    , tac : Int
    , tima : Int
    , tma : Int
    , triggeredInterrupt : Bool
    }


timerInit : Timer
timerInit =
    { divider = 0
    , tac = 0
    , tima = 0
    , tma = 0
    , triggeredInterrupt = False
    }


timerEmulate : Int -> Timer -> Timer
timerEmulate cycles timer =
    let
        updatedTima =
            if timerEnabled timer then
                timer.tima + countOverflows timer.divider cycles (timaOverflowBitPosition timer)

            else
                timer.tima

        timaOverflowed =
            updatedTima > 0xFF
    in
    { divider = Bitwise.and 0xFFFF (timer.divider + cycles)
    , tac = timer.tac
    , tima =
        if timaOverflowed then
            timer.tma + Bitwise.and 0xFF updatedTima

        else
            updatedTima
    , tma = timer.tma
    , triggeredInterrupt = timaOverflowed
    }


readDivider : Timer -> Int
readDivider timer =
    -- Internally, div is 16-bit wide. But only the most significant byte is exposed.
    Bitwise.shiftRightZfBy 8 timer.divider


readTac : Timer -> Int
readTac timer =
    timer.tac


readTima : Timer -> Int
readTima timer =
    timer.tima


readTma : Timer -> Int
readTma timer =
    timer.tma


resetDivider : Timer -> Timer
resetDivider timer =
    let
        updatedTima =
            if timerEnabled timer then
                timer.divider
                    |> Bitwise.shiftRightZfBy (timaOverflowBitPosition timer)
                    |> Bitwise.and 0x01
                    |> (+) timer.tima

            else
                timer.tima

        timaOverflowed =
            updatedTima > 0xFF
    in
    -- Writing will always reset to 0x00, regadless of actual written value
    { divider = 0x00
    , tac = timer.tac
    , tima =
        if timaOverflowed then
            timer.tma

        else
            updatedTima
    , tma = timer.tma
    , triggeredInterrupt = timaOverflowed || timer.triggeredInterrupt
    }


writeTac : Int -> Timer -> Timer
writeTac value timer =
    { divider = timer.divider
    , tac = value
    , tima = timer.tima
    , tma = timer.tma
    , triggeredInterrupt = timer.triggeredInterrupt
    }


writeTima : Int -> Timer -> Timer
writeTima value timer =
    { divider = timer.divider
    , tac = timer.tac
    , tima = value
    , tma = timer.tma
    , triggeredInterrupt = timer.triggeredInterrupt
    }


writeTma : Int -> Timer -> Timer
writeTma value timer =
    { divider = timer.divider
    , tac = timer.tac
    , tima = timer.tima
    , tma = value
    , triggeredInterrupt = timer.triggeredInterrupt
    }



-- Internals


countOverflows : Int -> Int -> Int -> Int
countOverflows a b bitPosition =
    let
        previousOverflows =
            Bitwise.shiftRightZfBy (bitPosition + 1) a

        overflows =
            Bitwise.shiftRightZfBy (bitPosition + 1) (a + b)
    in
    overflows - previousOverflows


{-| Cycles until TIMA overflows, which asks for an interrupt.
-}
timerCyclesToNextEvent : Timer -> Int
timerCyclesToNextEvent timer =
    if timerEnabled timer then
        let
            shift =
                timaOverflowBitPosition timer + 1
        in
        Bitwise.shiftLeftBy shift (Bitwise.shiftRightZfBy shift timer.divider + 0x0100 - timer.tima) - timer.divider

    else
        noEvent


noEvent : Int
noEvent =
    cyclesPerSecond


timerEnabled : Timer -> Bool
timerEnabled timer =
    Bitwise.and 0x04 timer.tac == 0x04


timaOverflowBitPosition : Timer -> Int
timaOverflowBitPosition timer =
    case Bitwise.and 0x03 timer.tac of
        0x00 ->
            9

        0x01 ->
            3

        0x02 ->
            5

        -- Only 0x03 can happen, but the compiler cannot infer that. So we just match on everything.
        _ ->
            7



-- GAMEBOY


type alias GameBoy =
    { cpu : CPU
    , ppu : PPU
    , timer : Timer
    , apu : APU
    , workRamBank0 : RAM
    , workRamBank1 : RAM
    , hram : RAM
    , bootRomDisabled : Bool
    , cartridge : Cartridge
    , joypad : Joypad
    , lastInstructionCycles : Int
    , -- Cycles run that the PPU, the timer and the sound haven't been moved on by yet, as
      -- nothing happens in them that the CPU or the speakers could notice (catchUp).
      unappliedCycles : Int
    , -- When unappliedCycles gets this high, something happens. 0 to see at once.
      cyclesToNextEvent : Int
    }


gameBoyInit : Cartridge -> Bool -> GameBoy
gameBoyInit cartridge apuEnabled =
    { cpu = cpuInit
    , ppu = ppuInit
    , timer = timerInit
    , apu = apuInit apuEnabled
    , workRamBank0 = initZero 0x1000
    , workRamBank1 = initZero 0x1000
    , hram = ramInit 0x7F
    , bootRomDisabled = True
    , cartridge = cartridge
    , joypad = joypadInit
    , lastInstructionCycles = 0
    , unappliedCycles = 0
    , cyclesToNextEvent = 0
    }


setButtonStatus : GameBoyButton -> Bool -> GameBoy -> GameBoy
setButtonStatus button status gameBoy =
    let
        joypad =
            gameBoy.joypad

        updatedJoypad =
            case button of
                Up ->
                    setUpPressed status joypad

                Down ->
                    setDownPressed status joypad

                Left ->
                    setLeftPressed status joypad

                Right ->
                    setRightPressed status joypad

                A ->
                    setAPressed status joypad

                B ->
                    setBPressed status joypad

                Start ->
                    setStartPressed status joypad

                Select ->
                    setSelectPressed status joypad
    in
    setJoypad updatedJoypad gameBoy


drainBuffers : GameBoy -> ( GameBoy, List ( Float, Float ), Maybe GameBoyScreen )
drainBuffers gameBoy =
    let
        ( updatedAPU, samples ) =
            apuDrainAudioBuffer gameBoy.apu

        ( updatedPPU, screen ) =
            getLastCompleteFrame gameBoy.ppu

        updatedGameBoy =
            setAPU updatedAPU (setPPU updatedPPU gameBoy)
    in
    ( updatedGameBoy, samples, screen )



-- Performance Optimized Setters


setPPU : PPU -> GameBoy -> GameBoy
setPPU ppu gameBoy =
    { cpu = gameBoy.cpu
    , ppu = ppu
    , timer = gameBoy.timer
    , apu = gameBoy.apu
    , workRamBank0 = gameBoy.workRamBank0
    , workRamBank1 = gameBoy.workRamBank1
    , hram = gameBoy.hram
    , bootRomDisabled = gameBoy.bootRomDisabled
    , cartridge = gameBoy.cartridge
    , joypad = gameBoy.joypad
    , lastInstructionCycles = gameBoy.lastInstructionCycles
    , unappliedCycles = gameBoy.unappliedCycles
    , cyclesToNextEvent = gameBoy.cyclesToNextEvent
    }


setAPU : APU -> GameBoy -> GameBoy
setAPU apu gameBoy =
    { cpu = gameBoy.cpu
    , ppu = gameBoy.ppu
    , timer = gameBoy.timer
    , apu = apu
    , workRamBank0 = gameBoy.workRamBank0
    , workRamBank1 = gameBoy.workRamBank1
    , hram = gameBoy.hram
    , bootRomDisabled = gameBoy.bootRomDisabled
    , cartridge = gameBoy.cartridge
    , joypad = gameBoy.joypad
    , lastInstructionCycles = gameBoy.lastInstructionCycles
    , unappliedCycles = gameBoy.unappliedCycles
    , cyclesToNextEvent = gameBoy.cyclesToNextEvent
    }


setJoypad : Joypad -> GameBoy -> GameBoy
setJoypad joypad gameBoy =
    { cpu = gameBoy.cpu
    , ppu = gameBoy.ppu
    , timer = gameBoy.timer
    , apu = gameBoy.apu
    , workRamBank0 = gameBoy.workRamBank0
    , workRamBank1 = gameBoy.workRamBank1
    , hram = gameBoy.hram
    , bootRomDisabled = gameBoy.bootRomDisabled
    , cartridge = gameBoy.cartridge
    , joypad = joypad
    , lastInstructionCycles = gameBoy.lastInstructionCycles
    , unappliedCycles = gameBoy.unappliedCycles
    , cyclesToNextEvent = gameBoy.cyclesToNextEvent
    }


setWorkRamBank0 : RAM -> GameBoy -> GameBoy
setWorkRamBank0 ram gameBoy =
    { cpu = gameBoy.cpu
    , ppu = gameBoy.ppu
    , timer = gameBoy.timer
    , apu = gameBoy.apu
    , workRamBank0 = ram
    , workRamBank1 = gameBoy.workRamBank1
    , hram = gameBoy.hram
    , bootRomDisabled = gameBoy.bootRomDisabled
    , cartridge = gameBoy.cartridge
    , joypad = gameBoy.joypad
    , lastInstructionCycles = gameBoy.lastInstructionCycles
    , unappliedCycles = gameBoy.unappliedCycles
    , cyclesToNextEvent = gameBoy.cyclesToNextEvent
    }


setWorkRamBank1 : RAM -> GameBoy -> GameBoy
setWorkRamBank1 ram gameBoy =
    { cpu = gameBoy.cpu
    , ppu = gameBoy.ppu
    , timer = gameBoy.timer
    , apu = gameBoy.apu
    , workRamBank0 = gameBoy.workRamBank0
    , workRamBank1 = ram
    , hram = gameBoy.hram
    , bootRomDisabled = gameBoy.bootRomDisabled
    , cartridge = gameBoy.cartridge
    , joypad = gameBoy.joypad
    , lastInstructionCycles = gameBoy.lastInstructionCycles
    , unappliedCycles = gameBoy.unappliedCycles
    , cyclesToNextEvent = gameBoy.cyclesToNextEvent
    }


setHRAM : RAM -> GameBoy -> GameBoy
setHRAM ram gameBoy =
    { cpu = gameBoy.cpu
    , ppu = gameBoy.ppu
    , timer = gameBoy.timer
    , apu = gameBoy.apu
    , workRamBank0 = gameBoy.workRamBank0
    , workRamBank1 = gameBoy.workRamBank1
    , hram = ram
    , bootRomDisabled = gameBoy.bootRomDisabled
    , cartridge = gameBoy.cartridge
    , joypad = gameBoy.joypad
    , lastInstructionCycles = gameBoy.lastInstructionCycles
    , unappliedCycles = gameBoy.unappliedCycles
    , cyclesToNextEvent = gameBoy.cyclesToNextEvent
    }


setUnappliedCycles : Int -> GameBoy -> GameBoy
setUnappliedCycles unappliedCycles gameBoy =
    { cpu = gameBoy.cpu
    , ppu = gameBoy.ppu
    , timer = gameBoy.timer
    , apu = gameBoy.apu
    , workRamBank0 = gameBoy.workRamBank0
    , workRamBank1 = gameBoy.workRamBank1
    , hram = gameBoy.hram
    , bootRomDisabled = gameBoy.bootRomDisabled
    , cartridge = gameBoy.cartridge
    , joypad = gameBoy.joypad
    , lastInstructionCycles = gameBoy.lastInstructionCycles
    , unappliedCycles = unappliedCycles
    , cyclesToNextEvent = gameBoy.cyclesToNextEvent
    }


setHaltedCycles : Int -> GameBoy -> GameBoy
setHaltedCycles unappliedCycles gameBoy =
    { cpu = gameBoy.cpu
    , ppu = gameBoy.ppu
    , timer = gameBoy.timer
    , apu = gameBoy.apu
    , workRamBank0 = gameBoy.workRamBank0
    , workRamBank1 = gameBoy.workRamBank1
    , hram = gameBoy.hram
    , bootRomDisabled = gameBoy.bootRomDisabled
    , cartridge = gameBoy.cartridge
    , joypad = gameBoy.joypad
    , lastInstructionCycles = 4
    , unappliedCycles = unappliedCycles
    , cyclesToNextEvent = gameBoy.cyclesToNextEvent
    }


{-| The components moved on: nothing is left to apply.
-}
setComponents : CPU -> PPU -> Timer -> APU -> Int -> GameBoy -> GameBoy
setComponents cpu ppu timer apu cyclesToNextEvent gameBoy =
    { cpu = cpu
    , ppu = ppu
    , timer = timer
    , apu = apu
    , workRamBank0 = gameBoy.workRamBank0
    , workRamBank1 = gameBoy.workRamBank1
    , hram = gameBoy.hram
    , bootRomDisabled = gameBoy.bootRomDisabled
    , cartridge = gameBoy.cartridge
    , joypad = gameBoy.joypad
    , lastInstructionCycles = gameBoy.lastInstructionCycles
    , unappliedCycles = 0
    , cyclesToNextEvent = cyclesToNextEvent
    }


setCPUAndCycles : CPU -> Int -> GameBoy -> GameBoy
setCPUAndCycles cpu cycles gameBoy =
    { cpu = cpu
    , ppu = gameBoy.ppu
    , timer = gameBoy.timer
    , apu = gameBoy.apu
    , workRamBank0 = gameBoy.workRamBank0
    , workRamBank1 = gameBoy.workRamBank1
    , hram = gameBoy.hram
    , bootRomDisabled = gameBoy.bootRomDisabled
    , cartridge = gameBoy.cartridge
    , joypad = gameBoy.joypad
    , lastInstructionCycles = cycles
    , unappliedCycles = gameBoy.unappliedCycles
    , cyclesToNextEvent = gameBoy.cyclesToNextEvent
    }


setTimer : Timer -> GameBoy -> GameBoy
setTimer timer gameBoy =
    { cpu = gameBoy.cpu
    , ppu = gameBoy.ppu
    , timer = timer
    , apu = gameBoy.apu
    , workRamBank0 = gameBoy.workRamBank0
    , workRamBank1 = gameBoy.workRamBank1
    , hram = gameBoy.hram
    , bootRomDisabled = gameBoy.bootRomDisabled
    , cartridge = gameBoy.cartridge
    , joypad = gameBoy.joypad
    , lastInstructionCycles = gameBoy.lastInstructionCycles
    , unappliedCycles = gameBoy.unappliedCycles
    , cyclesToNextEvent = gameBoy.cyclesToNextEvent
    }


setCartridge : Cartridge -> GameBoy -> GameBoy
setCartridge cartridge gameBoy =
    { cpu = gameBoy.cpu
    , ppu = gameBoy.ppu
    , timer = gameBoy.timer
    , apu = gameBoy.apu
    , workRamBank0 = gameBoy.workRamBank0
    , workRamBank1 = gameBoy.workRamBank1
    , hram = gameBoy.hram
    , bootRomDisabled = gameBoy.bootRomDisabled
    , cartridge = cartridge
    , joypad = gameBoy.joypad
    , lastInstructionCycles = gameBoy.lastInstructionCycles
    , unappliedCycles = gameBoy.unappliedCycles
    , cyclesToNextEvent = gameBoy.cyclesToNextEvent
    }


setCPU : CPU -> GameBoy -> GameBoy
setCPU cpu gameBoy =
    { cpu = cpu
    , ppu = gameBoy.ppu
    , timer = gameBoy.timer
    , apu = gameBoy.apu
    , workRamBank0 = gameBoy.workRamBank0
    , workRamBank1 = gameBoy.workRamBank1
    , hram = gameBoy.hram
    , bootRomDisabled = gameBoy.bootRomDisabled
    , cartridge = gameBoy.cartridge
    , joypad = gameBoy.joypad
    , lastInstructionCycles = gameBoy.lastInstructionCycles
    , unappliedCycles = gameBoy.unappliedCycles
    , cyclesToNextEvent = gameBoy.cyclesToNextEvent
    }


setLastInstructionCycles : Int -> GameBoy -> GameBoy
setLastInstructionCycles lastInstructionCycles gameBoy =
    { cpu = gameBoy.cpu
    , ppu = gameBoy.ppu
    , timer = gameBoy.timer
    , apu = gameBoy.apu
    , workRamBank0 = gameBoy.workRamBank0
    , workRamBank1 = gameBoy.workRamBank1
    , hram = gameBoy.hram
    , bootRomDisabled = gameBoy.bootRomDisabled
    , cartridge = gameBoy.cartridge
    , joypad = gameBoy.joypad
    , lastInstructionCycles = lastInstructionCycles
    , unappliedCycles = gameBoy.unappliedCycles
    , cyclesToNextEvent = gameBoy.cyclesToNextEvent
    }


setCPULastInstructionCycles : CPU -> Int -> GameBoy -> GameBoy
setCPULastInstructionCycles cpu lastInstructionCycles gameBoy =
    { cpu = cpu
    , ppu = gameBoy.ppu
    , timer = gameBoy.timer
    , apu = gameBoy.apu
    , workRamBank0 = gameBoy.workRamBank0
    , workRamBank1 = gameBoy.workRamBank1
    , hram = gameBoy.hram
    , bootRomDisabled = gameBoy.bootRomDisabled
    , cartridge = gameBoy.cartridge
    , joypad = gameBoy.joypad
    , lastInstructionCycles = lastInstructionCycles
    , unappliedCycles = gameBoy.unappliedCycles
    , cyclesToNextEvent = gameBoy.cyclesToNextEvent
    }



-- MMU


mmuReadWord8 : GameBoy -> MemoryAddress -> Int
mmuReadWord8 gameBoy address =
    {-
       This could be solved more elegantly, but as memory access is happening every cycle, we have to implement this in the most
       performant way with as little as possible overhead.
    -}
    if address <= 0x0100 && not gameBoy.bootRomDisabled then
        -- Practically, those values will never be read anymore as the bootrom support was removed during early development to avoid
        -- copyright and trademark issues. But if they are, we just treat the whole boot ROM as a series of NOPs.
        0x00

    else if address <= 0x7FFF then
        -- Cartridge ROM
        cartridgeReadWord8 gameBoy.cartridge address

    else if address >= 0x8000 && address <= 0x9FFF then
        -- VRAM
        readVRAM gameBoy.ppu (address - 0x8000)

    else if address >= 0xA000 && address <= 0xBFFF then
        -- Cartridge RAM
        cartridgeReadWord8 gameBoy.cartridge address

    else if address >= 0xC000 && address <= 0xCFFF then
        -- Work RAM Bank 0
        ramReadWord8 gameBoy.workRamBank0 (address - 0xC000)

    else if address >= 0xD000 && address <= 0xDFFF then
        -- Work RAM Bank 1
        ramReadWord8 gameBoy.workRamBank1 (address - 0xD000)

    else if address >= 0xE000 && address <= 0xEFFF then
        -- Work RAM Bank 0 (Mirror)
        ramReadWord8 gameBoy.workRamBank0 (address - 0xE000)

    else if address >= 0xF000 && address <= 0xFDFF then
        -- Work RAM Bank 1 (Partial Mirror)
        ramReadWord8 gameBoy.workRamBank1 (address - 0xF000)

    else if address >= 0xFE00 && address <= 0xFE9F then
        -- OAM
        readOamRam gameBoy.ppu (address - 0xFE00)

    else if address >= 0xFF80 && address <= 0xFFFE then
        -- HRAM
        ramReadWord8 gameBoy.hram (address - 0xFF80)

    else if address == 0xFF00 then
        readRegister gameBoy.joypad

    else if address == 0xFF04 then
        readDivider (timerEmulate gameBoy.unappliedCycles gameBoy.timer)

    else if address == 0xFF05 then
        readTima (timerEmulate gameBoy.unappliedCycles gameBoy.timer)

    else if address == 0xFF06 then
        readTma gameBoy.timer

    else if address == 0xFF07 then
        readTac gameBoy.timer

    else if address == 0xFF10 then
        readNR10 gameBoy.apu

    else if address == 0xFF11 then
        readNR11 gameBoy.apu

    else if address == 0xFF12 then
        readNR12 gameBoy.apu

    else if address == 0xFF13 then
        readNR13 gameBoy.apu

    else if address == 0xFF14 then
        readNR14 gameBoy.apu

    else if address == 0xFF16 then
        readNR21 gameBoy.apu

    else if address == 0xFF17 then
        readNR22 gameBoy.apu

    else if address == 0xFF18 then
        readNR23 gameBoy.apu

    else if address == 0xFF19 then
        readNR24 gameBoy.apu

    else if address == 0xFF1A then
        readNR30 gameBoy.apu

    else if address == 0xFF1B then
        readNR31 gameBoy.apu

    else if address == 0xFF1C then
        readNR32 gameBoy.apu

    else if address == 0xFF1D then
        readNR33 gameBoy.apu

    else if address == 0xFF1E then
        readNR34 gameBoy.apu

    else if address == 0xFF20 then
        readNR41 gameBoy.apu

    else if address == 0xFF21 then
        readNR42 gameBoy.apu

    else if address == 0xFF22 then
        readNR43 gameBoy.apu

    else if address == 0xFF23 then
        readNR44 gameBoy.apu

    else if address == 0xFF24 then
        readNR50 gameBoy.apu

    else if address == 0xFF25 then
        readNR51 gameBoy.apu

    else if address == 0xFF26 then
        readNR52 gameBoy.apu

    else if address >= 0xFF30 && address <= 0xFF3F then
        apuReadWaveRam (address - 0xFF30) gameBoy.apu

    else if address == 0xFF40 then
        readLCDC gameBoy.ppu

    else if address == 0xFF41 then
        readLCDStatus gameBoy.ppu

    else if address == 0xFF42 then
        readScrollY gameBoy.ppu

    else if address == 0xFF43 then
        readScrollX gameBoy.ppu

    else if address == 0xFF44 then
        readLY gameBoy.ppu

    else if address == 0xFF45 then
        readLYC gameBoy.ppu

    else if address == 0xFF47 then
        readBackgroundPalette gameBoy.ppu

    else if address == 0xFF48 then
        readObjectPalette0 gameBoy.ppu

    else if address == 0xFF49 then
        readObjectPalette1 gameBoy.ppu

    else if address == 0xFF4A then
        readWindowY gameBoy.ppu

    else if address == 0xFF4B then
        readWindowX gameBoy.ppu

    else if address == 0xFF50 then
        if gameBoy.bootRomDisabled then
            0x01

        else
            0x00

    else if address == 0xFF0F then
        gameBoy.cpu.interruptFlag

    else if address == 0xFFFF then
        gameBoy.cpu.interruptEnable

    else
        0xFF


mmuWriteWord8 : MemoryAddress -> Int -> GameBoy -> GameBoy
mmuWriteWord8 address value gameBoy =
    let
        sanitizedValue =
            Bitwise.and 0xFF value
    in
    if address <= 0x7FFF then
        -- Cartridge ROM, will be intercepted by a possible memory bank controller
        setCartridge (cartridgeWriteWord8 address value gameBoy.cartridge) gameBoy

    else if address >= 0x8000 && address <= 0x9FFF then
        -- VRAM
        setPPU (writeVRAM (address - 0x8000) sanitizedValue gameBoy.ppu) gameBoy

    else if address >= 0xA000 && address <= 0xBFFF then
        -- Cartridge RAM
        setCartridge (cartridgeWriteWord8 address value gameBoy.cartridge) gameBoy

    else if address >= 0xC000 && address <= 0xCFFF then
        -- Work RAM Bank 0
        setWorkRamBank0 (ramWriteWord8 (address - 0xC000) sanitizedValue gameBoy.workRamBank0) gameBoy

    else if address >= 0xD000 && address <= 0xDFFF then
        -- Work RAM Bank 1
        setWorkRamBank1 (ramWriteWord8 (address - 0xD000) sanitizedValue gameBoy.workRamBank1) gameBoy

    else if address >= 0xE000 && address <= 0xEFFF then
        -- Work RAM Bank 0 (Mirror)
        setWorkRamBank0 (ramWriteWord8 (address - 0xE000) sanitizedValue gameBoy.workRamBank0) gameBoy

    else if address >= 0xF000 && address <= 0xFDFF then
        -- Work RAM Bank 1 (Partial Mirror)
        setWorkRamBank1 (ramWriteWord8 (address - 0xF000) sanitizedValue gameBoy.workRamBank1) gameBoy

    else if address >= 0xFE00 && address <= 0xFE9F then
        -- OAM
        setPPU (writeOAMRam (address - 0xFE00) sanitizedValue gameBoy.ppu) gameBoy

    else if address >= 0xFF80 && address <= 0xFFFE then
        -- HRAM
        setHRAM (ramWriteWord8 (address - 0xFF80) sanitizedValue gameBoy.hram) gameBoy

    else if address == 0xFF00 then
        setJoypad (writeRegister sanitizedValue gameBoy.joypad) gameBoy

    else if (address >= 0xFF04 && address <= 0xFF07) || (address >= 0xFF10 && address <= 0xFF3F) then
        writeTimerOrSound address sanitizedValue (applyCycles gameBoy)

    else if address == 0xFF40 then
        setPPU (writeLCDC sanitizedValue gameBoy.ppu) gameBoy

    else if address == 0xFF41 then
        setPPU (writeLCDStatus sanitizedValue gameBoy.ppu) gameBoy

    else if address == 0xFF42 then
        setPPU (writeScrollY sanitizedValue gameBoy.ppu) gameBoy

    else if address == 0xFF43 then
        setPPU (writeScrollX sanitizedValue gameBoy.ppu) gameBoy

    else if address == 0xFF44 then
        setPPU (writeLY sanitizedValue gameBoy.ppu) gameBoy

    else if address == 0xFF45 then
        setPPU (writeLYC sanitizedValue gameBoy.ppu) gameBoy

    else if address == 0xFF46 then
        oamDMATransfer sanitizedValue gameBoy

    else if address == 0xFF47 then
        setPPU (writeBackgroundPalette sanitizedValue gameBoy.ppu) gameBoy

    else if address == 0xFF48 then
        setPPU (writeObjectPalette0 sanitizedValue gameBoy.ppu) gameBoy

    else if address == 0xFF49 then
        setPPU (writeObjectPalette1 sanitizedValue gameBoy.ppu) gameBoy

    else if address == 0xFF4A then
        setPPU (writeWindowY sanitizedValue gameBoy.ppu) gameBoy

    else if address == 0xFF4B then
        setPPU (writeWindowX sanitizedValue gameBoy.ppu) gameBoy

    else if address == 0xFF50 then
        { gameBoy | bootRomDisabled = True }

    else if address == 0xFF0F then
        setCPU (setInterruptFlag sanitizedValue gameBoy.cpu) gameBoy

    else if address == 0xFFFF then
        setCPU (setInterruptEnable sanitizedValue gameBoy.cpu) gameBoy

    else
        gameBoy


{-| The registers of the timer and the sound, after applyCycles.
-}
writeTimerOrSound : MemoryAddress -> Int -> GameBoy -> GameBoy
writeTimerOrSound address value gameBoy =
    if address == 0xFF04 then
        setTimer (resetDivider gameBoy.timer) gameBoy

    else if address == 0xFF05 then
        setTimer (writeTima value gameBoy.timer) gameBoy

    else if address == 0xFF06 then
        setTimer (writeTma value gameBoy.timer) gameBoy

    else if address == 0xFF07 then
        setTimer (writeTac value gameBoy.timer) gameBoy

    else if address == 0xFF10 then
        setAPU (writeNR10 value gameBoy.apu) gameBoy

    else if address == 0xFF11 then
        setAPU (writeNR11 value gameBoy.apu) gameBoy

    else if address == 0xFF12 then
        setAPU (writeNR12 value gameBoy.apu) gameBoy

    else if address == 0xFF13 then
        setAPU (writeNR13 value gameBoy.apu) gameBoy

    else if address == 0xFF14 then
        setAPU (writeNR14 value gameBoy.apu) gameBoy

    else if address == 0xFF16 then
        setAPU (writeNR21 value gameBoy.apu) gameBoy

    else if address == 0xFF17 then
        setAPU (writeNR22 value gameBoy.apu) gameBoy

    else if address == 0xFF18 then
        setAPU (writeNR23 value gameBoy.apu) gameBoy

    else if address == 0xFF19 then
        setAPU (writeNR24 value gameBoy.apu) gameBoy

    else if address == 0xFF1A then
        setAPU (writeNR30 value gameBoy.apu) gameBoy

    else if address == 0xFF1B then
        setAPU (writeNR31 value gameBoy.apu) gameBoy

    else if address == 0xFF1C then
        setAPU (writeNR32 value gameBoy.apu) gameBoy

    else if address == 0xFF1D then
        setAPU (writeNR33 value gameBoy.apu) gameBoy

    else if address == 0xFF1E then
        setAPU (writeNR34 value gameBoy.apu) gameBoy

    else if address == 0xFF20 then
        setAPU (writeNR41 value gameBoy.apu) gameBoy

    else if address == 0xFF21 then
        setAPU (writeNR42 value gameBoy.apu) gameBoy

    else if address == 0xFF22 then
        setAPU (writeNR43 value gameBoy.apu) gameBoy

    else if address == 0xFF23 then
        setAPU (writeNR44 value gameBoy.apu) gameBoy

    else if address == 0xFF24 then
        setAPU (writeNR50 value gameBoy.apu) gameBoy

    else if address == 0xFF25 then
        setAPU (writeNR51 value gameBoy.apu) gameBoy

    else if address == 0xFF26 then
        setAPU (writeNR52 value gameBoy.apu) gameBoy

    else if address >= 0xFF30 then
        setAPU (apuWriteWaveRam (address - 0xFF30) value gameBoy.apu) gameBoy

    else
        gameBoy


readWord16 : GameBoy -> MemoryAddress -> Int
readWord16 gameBoy address =
    let
        highByte =
            mmuReadWord8 gameBoy (address + 1)

        lowByte =
            mmuReadWord8 gameBoy address
    in
    Bitwise.or (Bitwise.shiftLeftBy 8 highByte) lowByte


writeWord16 : MemoryAddress -> Int -> GameBoy -> GameBoy
writeWord16 address value gameBoy =
    let
        highByte =
            Bitwise.and 0xFF00 value |> Bitwise.shiftRightZfBy 8

        lowByte =
            Bitwise.and 0xFF value
    in
    gameBoy
        |> mmuWriteWord8 address lowByte
        |> mmuWriteWord8 (address + 1) highByte


readWord8Chunk : GameBoy -> MemoryAddress -> Int -> Array Int
readWord8Chunk gameBoy startAddress length =
    -- This function is often used for reading a chunk from work RAM 0 or 1. We're special-casing those address ranges here for performance reasons.
    if startAddress >= 0xC000 && startAddress + length <= 0xCFFF then
        readWord8Slice gameBoy.workRamBank0 (startAddress - 0xC000) length

    else if startAddress >= 0xD000 && startAddress + length <= 0xDFFF then
        readWord8Slice gameBoy.workRamBank1 (startAddress - 0xD000) length

    else
        -- TODO: This seems like a good candidate for a performance improvement
        List.repeat length startAddress
            |> List.indexedMap (+)
            |> List.map (mmuReadWord8 gameBoy)
            |> Array.fromList



-- Helpers


oamDMATransfer : Int -> GameBoy -> GameBoy
oamDMATransfer byte gameBoy =
    let
        chunk =
            readWord8Chunk gameBoy (Bitwise.shiftLeftBy 8 byte) (40 * 4)
    in
    setPPU (replaceOAMRam chunk gameBoy.ppu) gameBoy



-- EFFECT READER


type alias Reader a =
    GameBoy -> ( a, GameBoy )



-- EFFECT WRITER


type alias Writer a =
    a -> GameBoy -> GameBoy



-- EFFECT


type alias Effect =
    GameBoy -> GameBoy



-- EFFECT OPERAND


read8Immediate : Reader Int
read8Immediate gameBoy =
    let
        pc =
            readRegisterPC gameBoy.cpu

        value =
            mmuReadWord8 gameBoy pc

        updatedPc =
            pc + 1

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 4

        updatedCpu =
            writeRegisterPC updatedPc gameBoy.cpu

        updatedGameBoy =
            setCPULastInstructionCycles updatedCpu updatedLastInstructionCycles gameBoy
    in
    ( value, updatedGameBoy )


read16Immediate : Reader Int
read16Immediate gameBoy =
    let
        pc =
            readRegisterPC gameBoy.cpu

        value =
            readWord16 gameBoy pc

        updatedPc =
            pc + 2

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 8

        updatedCpu =
            writeRegisterPC updatedPc gameBoy.cpu

        updatedGameBoy =
            setCPULastInstructionCycles updatedCpu updatedLastInstructionCycles gameBoy
    in
    ( value, updatedGameBoy )


read8IndirectHL : Reader Int
read8IndirectHL gameBoy =
    let
        value =
            mmuReadWord8 gameBoy (readRegisterHL gameBoy.cpu)

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 4

        updatedGameBoy =
            setLastInstructionCycles updatedLastInstructionCycles gameBoy
    in
    ( value, updatedGameBoy )


read8IndirectBC : Reader Int
read8IndirectBC gameBoy =
    let
        value =
            mmuReadWord8 gameBoy (readRegisterBC gameBoy.cpu)

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 4

        updatedGameBoy =
            setLastInstructionCycles updatedLastInstructionCycles gameBoy
    in
    ( value, updatedGameBoy )


read8IndirectDE : Reader Int
read8IndirectDE gameBoy =
    let
        value =
            mmuReadWord8 gameBoy (readRegisterDE gameBoy.cpu)

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 4

        updatedGameBoy =
            setLastInstructionCycles updatedLastInstructionCycles gameBoy
    in
    ( value, updatedGameBoy )


read8IndirectC : Reader Int
read8IndirectC gameBoy =
    let
        value =
            mmuReadWord8 gameBoy (readRegisterC gameBoy.cpu + 0xFF00)

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 4

        updatedGameBoy =
            setLastInstructionCycles updatedLastInstructionCycles gameBoy
    in
    ( value, updatedGameBoy )


read8IndirectWord16Operand : Reader Int
read8IndirectWord16Operand gameBoy =
    let
        pc =
            readRegisterPC gameBoy.cpu

        address =
            readWord16 gameBoy pc

        value =
            mmuReadWord8 gameBoy address

        updatedPc =
            pc + 2

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 12

        updatedCpu =
            writeRegisterPC updatedPc gameBoy.cpu

        updatedGameBoy =
            setCPULastInstructionCycles updatedCpu updatedLastInstructionCycles gameBoy
    in
    ( value, updatedGameBoy )


read8IndirectWord8Operand : Reader Int
read8IndirectWord8Operand gameBoy =
    let
        pc =
            readRegisterPC gameBoy.cpu

        address =
            mmuReadWord8 gameBoy pc + 0xFF00

        value =
            mmuReadWord8 gameBoy address

        updatedPc =
            pc + 1

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 8

        updatedCpu =
            writeRegisterPC updatedPc gameBoy.cpu

        updatedGameBoy =
            setCPULastInstructionCycles updatedCpu updatedLastInstructionCycles gameBoy
    in
    ( value, updatedGameBoy )


read8IndirectHLPostIncrement : Reader Int
read8IndirectHLPostIncrement gameBoy =
    let
        hl =
            readRegisterHL gameBoy.cpu

        value =
            mmuReadWord8 gameBoy hl

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 4

        updatedHl =
            hl + 1

        updatedCpu =
            writeRegisterHL updatedHl gameBoy.cpu

        updatedGameBoy =
            setCPULastInstructionCycles updatedCpu updatedLastInstructionCycles gameBoy
    in
    ( value, updatedGameBoy )


read8IndirectHLPostDecrement : Reader Int
read8IndirectHLPostDecrement gameBoy =
    let
        hl =
            readRegisterHL gameBoy.cpu

        value =
            mmuReadWord8 gameBoy hl

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 4

        updatedHl =
            hl - 1

        updatedCpu =
            writeRegisterHL updatedHl gameBoy.cpu

        updatedGameBoy =
            setCPULastInstructionCycles updatedCpu updatedLastInstructionCycles gameBoy
    in
    ( value, updatedGameBoy )


write8IndirectHL : Writer Int
write8IndirectHL value gameBoy =
    let
        address =
            readRegisterHL gameBoy.cpu

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 4

        updatedGameBoyA =
            mmuWriteWord8 address value gameBoy
    in
    setLastInstructionCycles updatedLastInstructionCycles updatedGameBoyA


write8IndirectBC : Writer Int
write8IndirectBC value gameBoy =
    let
        address =
            readRegisterBC gameBoy.cpu

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 4

        updatedGameBoyA =
            mmuWriteWord8 address value gameBoy
    in
    setLastInstructionCycles updatedLastInstructionCycles updatedGameBoyA


write8IndirectDE : Writer Int
write8IndirectDE value gameBoy =
    let
        address =
            readRegisterDE gameBoy.cpu

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 4

        updatedGameBoyA =
            mmuWriteWord8 address value gameBoy
    in
    setLastInstructionCycles updatedLastInstructionCycles updatedGameBoyA


write8IndirectC : Writer Int
write8IndirectC value gameBoy =
    let
        address =
            readRegisterC gameBoy.cpu + 0xFF00

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 4

        updatedGameBoyA =
            mmuWriteWord8 address value gameBoy
    in
    setLastInstructionCycles updatedLastInstructionCycles updatedGameBoyA


write16IndirectWord16Operand : Writer Int
write16IndirectWord16Operand value gameBoy =
    let
        pc =
            readRegisterPC gameBoy.cpu

        address =
            readWord16 gameBoy pc

        updatedPc =
            pc + 2

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 16

        updatedCpu =
            writeRegisterPC updatedPc gameBoy.cpu

        updatedGameBoyA =
            setCPULastInstructionCycles updatedCpu updatedLastInstructionCycles gameBoy
    in
    writeWord16 address value updatedGameBoyA


write8IndirectWord8Operand : Writer Int
write8IndirectWord8Operand value gameBoy =
    let
        pc =
            readRegisterPC gameBoy.cpu

        address =
            mmuReadWord8 gameBoy pc + 0xFF00

        updatedPc =
            pc + 1

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 8

        updatedCpu =
            writeRegisterPC updatedPc gameBoy.cpu

        updatedGameBoyA =
            setCPULastInstructionCycles updatedCpu updatedLastInstructionCycles gameBoy
    in
    mmuWriteWord8 address value updatedGameBoyA


write8IndirectWord16Operand : Writer Int
write8IndirectWord16Operand value gameBoy =
    let
        pc =
            readRegisterPC gameBoy.cpu

        address =
            readWord16 gameBoy pc

        updatedPc =
            pc + 2

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 12

        updatedCpu =
            writeRegisterPC updatedPc gameBoy.cpu

        updatedGameBoyA =
            setCPULastInstructionCycles updatedCpu updatedLastInstructionCycles gameBoy
    in
    mmuWriteWord8 address value updatedGameBoyA


write8IndirectHLPostIncrement : Writer Int
write8IndirectHLPostIncrement value gameBoy =
    let
        hl =
            readRegisterHL gameBoy.cpu

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 4

        updatedHl =
            hl + 1

        updatedGameBoyA =
            mmuWriteWord8 hl value gameBoy

        updatedCpu =
            writeRegisterHL updatedHl updatedGameBoyA.cpu
    in
    setCPULastInstructionCycles updatedCpu updatedLastInstructionCycles updatedGameBoyA


write8IndirectHLPostDecrement : Writer Int
write8IndirectHLPostDecrement value gameBoy =
    let
        hl =
            readRegisterHL gameBoy.cpu

        updatedLastInstructionCycles =
            gameBoy.lastInstructionCycles + 4

        updatedHl =
            hl - 1

        updatedGameBoyA =
            mmuWriteWord8 hl value gameBoy

        updatedCpu =
            writeRegisterHL updatedHl updatedGameBoyA.cpu
    in
    setCPULastInstructionCycles updatedCpu updatedLastInstructionCycles updatedGameBoyA


read8RegisterA : Reader Int
read8RegisterA gameBoy =
    ( readRegisterA gameBoy.cpu, gameBoy )


read8RegisterAF : Reader Int
read8RegisterAF gameBoy =
    ( readRegisterAF gameBoy.cpu, gameBoy )


read8RegisterB : Reader Int
read8RegisterB gameBoy =
    ( readRegisterB gameBoy.cpu, gameBoy )


read16RegisterBC : Reader Int
read16RegisterBC gameBoy =
    ( readRegisterBC gameBoy.cpu, gameBoy )


read8RegisterC : Reader Int
read8RegisterC gameBoy =
    ( readRegisterC gameBoy.cpu, gameBoy )


read8RegisterD : Reader Int
read8RegisterD gameBoy =
    ( readRegisterD gameBoy.cpu, gameBoy )


read16RegisterDE : Reader Int
read16RegisterDE gameBoy =
    ( readRegisterDE gameBoy.cpu, gameBoy )


read8RegisterE : Reader Int
read8RegisterE gameBoy =
    ( readRegisterE gameBoy.cpu, gameBoy )


read8RegisterH : Reader Int
read8RegisterH gameBoy =
    ( readRegisterH gameBoy.cpu, gameBoy )


read16RegisterHL : Reader Int
read16RegisterHL gameBoy =
    ( readRegisterHL gameBoy.cpu, gameBoy )


read8RegisterL : Reader Int
read8RegisterL gameBoy =
    ( readRegisterL gameBoy.cpu, gameBoy )


read16RegisterPC : Reader Int
read16RegisterPC gameBoy =
    ( readRegisterPC gameBoy.cpu, gameBoy )


read16RegisterSP : Reader Int
read16RegisterSP gameBoy =
    ( readRegisterSP gameBoy.cpu, gameBoy )


write8RegisterA : Writer Int
write8RegisterA value gameBoy =
    setCPU (writeRegisterA value gameBoy.cpu) gameBoy


write16RegisterAF : Writer Int
write16RegisterAF value gameBoy =
    setCPU (writeRegisterAF value gameBoy.cpu) gameBoy


write8RegisterB : Writer Int
write8RegisterB value gameBoy =
    setCPU (writeRegisterB value gameBoy.cpu) gameBoy


write16RegisterBC : Writer Int
write16RegisterBC value gameBoy =
    setCPU (writeRegisterBC value gameBoy.cpu) gameBoy


write8RegisterC : Writer Int
write8RegisterC value gameBoy =
    setCPU (writeRegisterC value gameBoy.cpu) gameBoy


write8RegisterD : Writer Int
write8RegisterD value gameBoy =
    setCPU (writeRegisterD value gameBoy.cpu) gameBoy


write16RegisterDE : Writer Int
write16RegisterDE value gameBoy =
    setCPU (writeRegisterDE value gameBoy.cpu) gameBoy


write8RegisterE : Writer Int
write8RegisterE value gameBoy =
    setCPU (writeRegisterE value gameBoy.cpu) gameBoy


write8RegisterF : Writer Int
write8RegisterF value gameBoy =
    setCPU (writeRegisterF value gameBoy.cpu) gameBoy


write8RegisterH : Writer Int
write8RegisterH value gameBoy =
    setCPU (writeRegisterH value gameBoy.cpu) gameBoy


write16RegisterHL : Writer Int
write16RegisterHL value gameBoy =
    setCPU (writeRegisterHL value gameBoy.cpu) gameBoy


write8RegisterL : Writer Int
write8RegisterL value gameBoy =
    setCPU (writeRegisterL value gameBoy.cpu) gameBoy


write16RegisterPC : Writer Int
write16RegisterPC value gameBoy =
    setCPU (writeRegisterPC value gameBoy.cpu) gameBoy


write16RegisterSP : Writer Int
write16RegisterSP value gameBoy =
    setCPU (writeRegisterSP value gameBoy.cpu) gameBoy



-- CPU OPCODE
-- 8-bit Arithmetic and Logic Instructions


opcodeAdc : Reader Int -> Effect
opcodeAdc reader gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writeAccumulatorAndFlags (aluAdc (readRegisterA gameBoy.cpu) value (readRegisterF after.cpu)) after


opcodeSbc : Reader Int -> Effect
opcodeSbc reader gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writeAccumulatorAndFlags (aluSbc (readRegisterA gameBoy.cpu) value (readRegisterF after.cpu)) after


opcodeAdd : Reader Int -> Effect
opcodeAdd reader gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writeAccumulatorAndFlags (aluAdd (readRegisterA gameBoy.cpu) value) after


opcodeSub : Reader Int -> Effect
opcodeSub reader gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writeAccumulatorAndFlags (aluSub (readRegisterA gameBoy.cpu) value) after


opcodeAnd : Reader Int -> Effect
opcodeAnd reader gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writeAccumulatorAndFlags (aluAnd (readRegisterA gameBoy.cpu) value) after


cp : Reader Int -> Effect
cp reader gameBoy =
    let
        ( value, after ) =
            reader gameBoy

        ( _, flags ) =
            aluSub (readRegisterA gameBoy.cpu) value
    in
    write8RegisterF flags after


opcodeDec : Reader Int -> Writer Int -> Effect
opcodeDec reader writer gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writeWithFlags writer (aluDec value (readRegisterF after.cpu)) after


opcodeInc : Reader Int -> Writer Int -> Effect
opcodeInc reader writer gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writeWithFlags writer (aluInc value (readRegisterF after.cpu)) after


opcodeOr : Reader Int -> Effect
opcodeOr reader gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writeAccumulatorAndFlags (aluOr (readRegisterA gameBoy.cpu) value) after


opcodeXor : Reader Int -> Effect
opcodeXor reader gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writeAccumulatorAndFlags (aluXor (readRegisterA gameBoy.cpu) value) after



-- 16-bit Arithmetic Instructions


opcodeAdd16 : Reader Int -> Effect
opcodeAdd16 reader gameBoy =
    let
        ( value, after ) =
            reader (extraCycles 4 gameBoy)
    in
    writeWithFlags write16RegisterHL (aluAdd16 (readRegisterHL gameBoy.cpu) value (readRegisterF after.cpu)) after


opcodeDec16 : Reader Int -> Writer Int -> Effect
opcodeDec16 reader writer gameBoy =
    let
        ( value, after ) =
            reader (extraCycles 4 gameBoy)
    in
    writer (aluDec16 value) after


opcodeInc16 : Reader Int -> Writer Int -> Effect
opcodeInc16 reader writer gameBoy =
    let
        ( value, after ) =
            reader (extraCycles 4 gameBoy)
    in
    writer (aluInc16 value) after



-- Bit Operations Instructions


opcodeBit : Int -> Reader Int -> Effect
opcodeBit index reader gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    write8RegisterF (aluBit index value (readRegisterF after.cpu)) after


opcodeSet : Int -> Reader Int -> Writer Int -> Effect
opcodeSet index reader writer gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writer (aluSet index value) after


opcodeRes : Int -> Reader Int -> Writer Int -> Effect
opcodeRes index reader writer gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writer (aluRes index value) after


opcodeSwap : Reader Int -> Writer Int -> Effect
opcodeSwap reader writer gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writeWithFlags writer (aluSwap value) after



-- Bit Shift Instructions


opcodeRlc : Reader Int -> Writer Int -> Effect
opcodeRlc reader writer gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writeWithFlags writer (aluRlc value) after


opcodeRrc : Reader Int -> Writer Int -> Effect
opcodeRrc reader writer gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writeWithFlags writer (aluRrc value) after


opcodeRl : Reader Int -> Writer Int -> Effect
opcodeRl reader writer gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writeWithFlags writer (aluRl value (readRegisterF after.cpu)) after


opcodeRr : Reader Int -> Writer Int -> Effect
opcodeRr reader writer gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writeWithFlags writer (aluRr value (readRegisterF after.cpu)) after


opcodeSla : Reader Int -> Writer Int -> Effect
opcodeSla reader writer gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writeWithFlags writer (aluSla value) after


opcodeSra : Reader Int -> Writer Int -> Effect
opcodeSra reader writer gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writeWithFlags writer (aluSra value) after


opcodeSrl : Reader Int -> Writer Int -> Effect
opcodeSrl reader writer gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writeWithFlags writer (aluSrl value) after


opcodeRla : Effect
opcodeRla gameBoy =
    writeAccumulatorAndFlags (aluRla (readRegisterA gameBoy.cpu) (readRegisterF gameBoy.cpu)) gameBoy


opcodeRra : Effect
opcodeRra gameBoy =
    writeAccumulatorAndFlags (aluRra (readRegisterA gameBoy.cpu) (readRegisterF gameBoy.cpu)) gameBoy


opcodeRlca : Effect
opcodeRlca gameBoy =
    writeAccumulatorAndFlags (aluRlca (readRegisterA gameBoy.cpu)) gameBoy


opcodeRrca : Effect
opcodeRrca gameBoy =
    writeAccumulatorAndFlags (aluRrca (readRegisterA gameBoy.cpu)) gameBoy



-- Load Instructions


ld : Writer Int -> Reader Int -> Effect
ld writer reader gameBoy =
    let
        ( value, after ) =
            reader gameBoy
    in
    writer value after


ldSPHL : Effect
ldSPHL gameBoy =
    write16RegisterSP (readRegisterHL gameBoy.cpu) (extraCycles 4 gameBoy)



-- Jumps and Subroutines


jpIndirectHL : Effect
jpIndirectHL gameBoy =
    -- JP (HL) is a special case as it only uses 4 cycles in total
    write16RegisterPC (readRegisterHL gameBoy.cpu) gameBoy


jp : Condition -> Reader Int -> Effect
jp condition reader gameBoy =
    let
        ( address, after ) =
            reader gameBoy
    in
    if check condition (readRegisterF after.cpu) then
        write16RegisterPC address (extraCycles 4 after)

    else
        after


jr : Condition -> Effect
jr condition gameBoy =
    let
        ( offset, after ) =
            read8Immediate gameBoy
    in
    if check condition (readRegisterF after.cpu) then
        setCPULastInstructionCycles
            (writeRegisterPC (readRegisterPC after.cpu + byteToSignedInt offset) after.cpu)
            (after.lastInstructionCycles + 4)
            after

    else
        after


call : Condition -> Effect
call condition gameBoy =
    let
        ( address, after ) =
            read16Immediate gameBoy
    in
    if check condition (readRegisterF after.cpu) then
        write16RegisterPC address (push read16RegisterPC after)

    else
        after


ret : Condition -> Effect
ret condition gameBoy =
    if check condition (readRegisterF gameBoy.cpu) then
        let
            extraCyclesAmount =
                if condition == Always then
                    4

                else
                    8
        in
        pop write16RegisterPC (extraCycles extraCyclesAmount gameBoy)

    else
        extraCycles 4 gameBoy


reti : Effect
reti gameBoy =
    ei (pop write16RegisterPC (extraCycles 4 gameBoy))


rst : Int -> Effect
rst memoryAddress gameBoy =
    write16RegisterPC memoryAddress (push read16RegisterPC gameBoy)



-- Stack Operations Instructions


push : Reader Int -> Effect
push reader gameBoy =
    let
        ( value, after ) =
            reader gameBoy

        cpu =
            writeRegisterSP (readRegisterSP after.cpu - 2) after.cpu
    in
    -- 4 cycles to move the stack pointer, and 8 to write.
    writeWord16 (readRegisterSP cpu) value (setCPULastInstructionCycles cpu (after.lastInstructionCycles + 12) after)


pop : Writer Int -> Effect
pop writer gameBoy =
    let
        sp =
            readRegisterSP gameBoy.cpu
    in
    writer
        (readWord16 gameBoy sp)
        (setCPULastInstructionCycles (writeRegisterSP (sp + 2) gameBoy.cpu) (gameBoy.lastInstructionCycles + 8) gameBoy)


addSPSignedImmediate : Effect
addSPSignedImmediate gameBoy =
    let
        ( value, after ) =
            read8Immediate (extraCycles 8 gameBoy)
    in
    writeWithFlags write16RegisterSP (add16Signed8 (readRegisterSP gameBoy.cpu) value) after


ldHLSPPlusSignedImmediate : Effect
ldHLSPPlusSignedImmediate gameBoy =
    let
        ( value, after ) =
            read8Immediate (extraCycles 4 gameBoy)
    in
    writeWithFlags write16RegisterHL (add16Signed8 (readRegisterSP gameBoy.cpu) value) after



-- Miscellaneous Instructions


nop : Effect
nop =
    identity


{-| An instruction the processor doesn't have: a real one stops for good on it, so this stays
there, with interrupts off.
-}
lockUp : Effect
lockUp gameBoy =
    setCPU
        (setInterruptData False gameBoy.cpu.interruptFlag False (writeRegisterPC (gameBoy.cpu.pc - 1) gameBoy.cpu))
        gameBoy


{-| A jump into memory that holds nothing reads 0xFF, which is this instruction, over and over,
until the stack has run over everything. Better to stop where it began (crashReport).
-}
rst38 : Effect
rst38 gameBoy =
    if mmuReadWord8 gameBoy gameBoy.cpu.pc == 0xFF then
        lockUp gameBoy

    else
        rst 0x38 gameBoy


opcodeCpl : Effect
opcodeCpl gameBoy =
    let
        ( result, delta ) =
            aluCpl (readRegisterA gameBoy.cpu)
    in
    writeAccumulatorAndFlags ( result, delta (readRegisterF gameBoy.cpu) ) gameBoy


scf : Effect
scf gameBoy =
    write8RegisterF
        (modifyFlags Unchanged (StaticValue False) (StaticValue False) (StaticValue True) (readRegisterF gameBoy.cpu))
        gameBoy


ccf : Effect
ccf gameBoy =
    write8RegisterF
        (modifyFlags Unchanged (StaticValue False) (StaticValue False) Complemented (readRegisterF gameBoy.cpu))
        gameBoy


ei : Effect
ei gameBoy =
    setCPU (setInterruptMasterEnable True gameBoy.cpu) gameBoy


di : Effect
di gameBoy =
    setCPU (setInterruptMasterEnable False gameBoy.cpu) gameBoy


opcodeDaa : Effect
opcodeDaa gameBoy =
    let
        ( result, delta ) =
            aluDaa (readRegisterA gameBoy.cpu) (readRegisterF gameBoy.cpu)
    in
    writeAccumulatorAndFlags ( result, delta (readRegisterF gameBoy.cpu) ) gameBoy


halt : Effect
halt gameBoy =
    setCPU (setHalted True gameBoy.cpu) gameBoy


extensionOpcode : Array Effect -> Effect
extensionOpcode mapper gameBoy =
    let
        ( opcode, gameBoyB ) =
            read8Immediate gameBoy
    in
    case Array.get opcode mapper of
        Just effect ->
            effect gameBoyB

        Nothing ->
            gameBoyB



-- Helpers


writeAccumulatorAndFlags : ( Int, Flags ) -> Effect
writeAccumulatorAndFlags ( result, flags ) gameBoy =
    setCPU (writeRegisterAAndF result flags gameBoy.cpu) gameBoy


{-| Writes an operation's result, and then its flags.
-}
writeWithFlags : Writer Int -> ( Int, Flags ) -> Effect
writeWithFlags writer ( value, flags ) gameBoy =
    write8RegisterF flags (writer value gameBoy)


extraCycles : Writer Int
extraCycles value gameBoy =
    setLastInstructionCycles (gameBoy.lastInstructionCycles + value) gameBoy



-- CPU OPCODEMAPPER


get : Int -> Effect
get opcode =
    case Array.get opcode opcodes of
        Just effect ->
            effect

        Nothing ->
            identity



-- Internal


opcodes : Array Effect
opcodes =
    Array.fromList
        [ -- 0x00
          nop
        , -- 0x01
          ld write16RegisterBC read16Immediate
        , -- 0x02
          ld write8IndirectBC read8RegisterA
        , -- 0x03
          opcodeInc16 read16RegisterBC write16RegisterBC
        , -- 0x04
          opcodeInc read8RegisterB write8RegisterB
        , -- 0x05
          opcodeDec read8RegisterB write8RegisterB
        , -- 0x06
          ld write8RegisterB read8Immediate
        , -- 0x07
          opcodeRlca
        , -- 0x08
          ld write16IndirectWord16Operand read16RegisterSP
        , -- 0x09
          opcodeAdd16 read16RegisterBC
        , -- 0x0A
          ld write8RegisterA read8IndirectBC
        , -- 0x0B
          opcodeDec16 read16RegisterBC write16RegisterBC
        , -- 0x0C
          opcodeInc read8RegisterC write8RegisterC
        , -- 0x0D
          opcodeDec read8RegisterC write8RegisterC
        , -- 0x0E
          ld write8RegisterC read8Immediate
        , -- 0x0F
          opcodeRrca
        , -- 0x10
          nop -- Stop
        , -- 0x11
          ld write16RegisterDE read16Immediate
        , -- 0x12
          ld write8IndirectDE read8RegisterA
        , -- 0x13
          opcodeInc16 read16RegisterDE write16RegisterDE
        , -- 0x14
          opcodeInc read8RegisterD write8RegisterD
        , -- 0x15
          opcodeDec read8RegisterD write8RegisterD
        , -- 0x16
          ld write8RegisterD read8Immediate
        , -- 0x17
          opcodeRla
        , -- 0x18
          jr Always
        , -- 0x19
          opcodeAdd16 read16RegisterDE
        , -- 0x1A
          ld write8RegisterA read8IndirectDE
        , -- 0x1B
          opcodeDec16 read16RegisterDE write16RegisterDE
        , -- 0x1C
          opcodeInc read8RegisterE write8RegisterE
        , -- 0x1D
          opcodeDec read8RegisterE write8RegisterE
        , -- 0x1E
          ld write8RegisterE read8Immediate
        , -- 0x1F
          opcodeRra
        , -- 0x20
          jr NotZero
        , -- 0x21
          ld write16RegisterHL read16Immediate
        , -- 0x22
          ld write8IndirectHLPostIncrement read8RegisterA
        , -- 0x23
          opcodeInc16 read16RegisterHL write16RegisterHL
        , -- 0x24
          opcodeInc read8RegisterH write8RegisterH
        , -- 0x25
          opcodeDec read8RegisterH write8RegisterH
        , -- 0x26
          ld write8RegisterH read8Immediate
        , -- 0x27
          opcodeDaa
        , -- 0x28
          jr IfZero
        , -- 0x29
          opcodeAdd16 read16RegisterHL
        , -- 0x2A
          ld write8RegisterA read8IndirectHLPostIncrement
        , -- 0x2B
          opcodeDec16 read16RegisterHL write16RegisterHL
        , -- 0x2C
          opcodeInc read8RegisterL write8RegisterL
        , -- 0x2D
          opcodeDec read8RegisterL write8RegisterL
        , -- 0x2E
          ld write8RegisterL read8Immediate
        , -- 0x2F
          opcodeCpl
        , -- 0x30
          jr NotCarry
        , -- 0x31
          ld write16RegisterSP read16Immediate
        , -- 0x32
          ld write8IndirectHLPostDecrement read8RegisterA
        , -- 0x33
          opcodeInc16 read16RegisterSP write16RegisterSP
        , -- 0x34
          opcodeInc read8IndirectHL write8IndirectHL
        , -- 0x35
          opcodeDec read8IndirectHL write8IndirectHL
        , -- 0x36
          ld write8IndirectHL read8Immediate
        , -- 0x37
          scf
        , -- 0x38
          jr IfCarry
        , -- 0x39
          opcodeAdd16 read16RegisterSP
        , -- 0x3A
          ld write8RegisterA read8IndirectHLPostDecrement
        , -- 0x3B
          opcodeDec16 read16RegisterSP write16RegisterSP
        , -- 0x3C
          opcodeInc read8RegisterA write8RegisterA
        , -- 0x3D
          opcodeDec read8RegisterA write8RegisterA
        , -- 0x3E
          ld write8RegisterA read8Immediate
        , -- 0x3F
          ccf
        , -- 0x40
          ld write8RegisterB read8RegisterB
        , -- 0x41
          ld write8RegisterB read8RegisterC
        , -- 0x42
          ld write8RegisterB read8RegisterD
        , -- 0x43
          ld write8RegisterB read8RegisterE
        , -- 0x44
          ld write8RegisterB read8RegisterH
        , -- 0x45
          ld write8RegisterB read8RegisterL
        , -- 0x46
          ld write8RegisterB read8IndirectHL
        , -- 0x47
          ld write8RegisterB read8RegisterA
        , -- 0x48
          ld write8RegisterC read8RegisterB
        , -- 0x49
          ld write8RegisterC read8RegisterC
        , -- 0x4A
          ld write8RegisterC read8RegisterD
        , -- 0x4B
          ld write8RegisterC read8RegisterE
        , -- 0x4C
          ld write8RegisterC read8RegisterH
        , -- 0x4D
          ld write8RegisterC read8RegisterL
        , -- 0x4E
          ld write8RegisterC read8IndirectHL
        , -- 0x4F
          ld write8RegisterC read8RegisterA
        , -- 0x50
          ld write8RegisterD read8RegisterB
        , -- 0x51
          ld write8RegisterD read8RegisterC
        , -- 0x52
          ld write8RegisterD read8RegisterD
        , -- 0x53
          ld write8RegisterD read8RegisterE
        , -- 0x54
          ld write8RegisterD read8RegisterH
        , -- 0x55
          ld write8RegisterD read8RegisterL
        , -- 0x56
          ld write8RegisterD read8IndirectHL
        , -- 0x57
          ld write8RegisterD read8RegisterA
        , -- 0x58
          ld write8RegisterE read8RegisterB
        , -- 0x59
          ld write8RegisterE read8RegisterC
        , -- 0x5A
          ld write8RegisterE read8RegisterD
        , -- 0x5B
          ld write8RegisterE read8RegisterE
        , -- 0x5C
          ld write8RegisterE read8RegisterH
        , -- 0x5D
          ld write8RegisterE read8RegisterL
        , -- 0x5E
          ld write8RegisterE read8IndirectHL
        , -- 0x5F
          ld write8RegisterE read8RegisterA
        , -- 0x60
          ld write8RegisterH read8RegisterB
        , -- 0x61
          ld write8RegisterH read8RegisterC
        , -- 0x62
          ld write8RegisterH read8RegisterD
        , -- 0x63
          ld write8RegisterH read8RegisterE
        , -- 0x64
          ld write8RegisterH read8RegisterH
        , -- 0x65
          ld write8RegisterH read8RegisterL
        , -- 0x66
          ld write8RegisterH read8IndirectHL
        , -- 0x67
          ld write8RegisterH read8RegisterA
        , -- 0x68
          ld write8RegisterL read8RegisterB
        , -- 0x69
          ld write8RegisterL read8RegisterC
        , -- 0x6A
          ld write8RegisterL read8RegisterD
        , -- 0x6B
          ld write8RegisterL read8RegisterE
        , -- 0x6C
          ld write8RegisterL read8RegisterH
        , -- 0x6D
          ld write8RegisterL read8RegisterL
        , -- 0x6E
          ld write8RegisterL read8IndirectHL
        , -- 0x6F
          ld write8RegisterL read8RegisterA
        , -- 0x70
          ld write8IndirectHL read8RegisterB
        , -- 0x71
          ld write8IndirectHL read8RegisterC
        , -- 0x72
          ld write8IndirectHL read8RegisterD
        , -- 0x73
          ld write8IndirectHL read8RegisterE
        , -- 0x74
          ld write8IndirectHL read8RegisterH
        , -- 0x75
          ld write8IndirectHL read8RegisterL
        , -- 0x76
          halt
        , -- 0x77
          ld write8IndirectHL read8RegisterA
        , -- 0x78
          ld write8RegisterA read8RegisterB
        , -- 0x79
          ld write8RegisterA read8RegisterC
        , -- 0x7A
          ld write8RegisterA read8RegisterD
        , -- 0x7B
          ld write8RegisterA read8RegisterE
        , -- 0x7C
          ld write8RegisterA read8RegisterH
        , -- 0x7D
          ld write8RegisterA read8RegisterL
        , -- 0x7E
          ld write8RegisterA read8IndirectHL
        , -- 0x7F
          ld write8RegisterA read8RegisterA
        , -- 0x80
          opcodeAdd read8RegisterB
        , -- 0x81
          opcodeAdd read8RegisterC
        , -- 0x82
          opcodeAdd read8RegisterD
        , -- 0x83
          opcodeAdd read8RegisterE
        , -- 0x84
          opcodeAdd read8RegisterH
        , -- 0x85
          opcodeAdd read8RegisterL
        , -- 0x86
          opcodeAdd read8IndirectHL
        , -- 0x87
          opcodeAdd read8RegisterA
        , -- 0x88
          opcodeAdc read8RegisterB
        , -- 0x89
          opcodeAdc read8RegisterC
        , -- 0x8A
          opcodeAdc read8RegisterD
        , -- 0x8B
          opcodeAdc read8RegisterE
        , -- 0x8C
          opcodeAdc read8RegisterH
        , -- 0x8D
          opcodeAdc read8RegisterL
        , -- 0x8E
          opcodeAdc read8IndirectHL
        , -- 0x8F
          opcodeAdc read8RegisterA
        , -- 0x90
          opcodeSub read8RegisterB
        , -- 0x91
          opcodeSub read8RegisterC
        , -- 0x92
          opcodeSub read8RegisterD
        , -- 0x93
          opcodeSub read8RegisterE
        , -- 0x94
          opcodeSub read8RegisterH
        , -- 0x95
          opcodeSub read8RegisterL
        , -- 0x96
          opcodeSub read8IndirectHL
        , -- 0x97
          opcodeSub read8RegisterA
        , -- 0x98
          opcodeSbc read8RegisterB
        , -- 0x99
          opcodeSbc read8RegisterC
        , -- 0x9A
          opcodeSbc read8RegisterD
        , -- 0x9B
          opcodeSbc read8RegisterE
        , -- 0x9C
          opcodeSbc read8RegisterH
        , -- 0x9D
          opcodeSbc read8RegisterL
        , -- 0x9E
          opcodeSbc read8IndirectHL
        , -- 0x9F
          opcodeSbc read8RegisterA
        , -- 0xA0
          opcodeAnd read8RegisterB
        , -- 0xA1
          opcodeAnd read8RegisterC
        , -- 0xA2
          opcodeAnd read8RegisterD
        , -- 0xA3
          opcodeAnd read8RegisterE
        , -- 0xA4
          opcodeAnd read8RegisterH
        , -- 0xA5
          opcodeAnd read8RegisterL
        , -- 0xA6
          opcodeAnd read8IndirectHL
        , -- 0xA7
          opcodeAnd read8RegisterA
        , -- 0xA8
          opcodeXor read8RegisterB
        , -- 0xA9
          opcodeXor read8RegisterC
        , -- 0xAA
          opcodeXor read8RegisterD
        , -- 0xAB
          opcodeXor read8RegisterE
        , -- 0xAC
          opcodeXor read8RegisterH
        , -- 0xAD
          opcodeXor read8RegisterL
        , -- 0xAE
          opcodeXor read8IndirectHL
        , -- 0xAF
          opcodeXor read8RegisterA
        , -- 0xB0
          opcodeOr read8RegisterB
        , -- 0xB1
          opcodeOr read8RegisterC
        , -- 0xB2
          opcodeOr read8RegisterD
        , -- 0xB3
          opcodeOr read8RegisterE
        , -- 0xB4
          opcodeOr read8RegisterH
        , -- 0xB5
          opcodeOr read8RegisterL
        , -- 0xB6
          opcodeOr read8IndirectHL
        , -- 0xB7
          opcodeOr read8RegisterA
        , -- 0xB8
          cp read8RegisterB
        , -- 0xB9
          cp read8RegisterC
        , -- 0xBA
          cp read8RegisterD
        , -- 0xBB
          cp read8RegisterE
        , -- 0xBC
          cp read8RegisterH
        , -- 0xBD
          cp read8RegisterL
        , -- 0xBE
          cp read8IndirectHL
        , -- 0xBF
          cp read8RegisterA
        , -- 0xC0
          ret NotZero
        , -- 0xC1
          pop write16RegisterBC
        , -- 0xC2
          jp NotZero read16Immediate
        , -- 0xC3
          jp Always read16Immediate
        , -- 0xC4
          call NotZero
        , -- 0xC5
          push read16RegisterBC
        , -- 0xC6
          opcodeAdd read8Immediate
        , -- 0xC7
          rst 0x00
        , -- 0xC8
          ret IfZero
        , -- 0xC9
          ret Always
        , -- 0xCA
          jp IfZero read16Immediate
        , -- 0xCB
          extensionOpcode prefixedOpcodes
        , -- 0xCC
          call IfZero
        , -- 0xCD
          call Always
        , -- 0xCE
          opcodeAdc read8Immediate
        , -- 0xCF
          rst 0x08
        , -- 0xD0
          ret NotCarry
        , -- 0xD1
          pop write16RegisterDE
        , -- 0xD2
          jp NotCarry read16Immediate
        , -- 0xD3
          lockUp --Illegal Opcode
        , -- 0xD4
          call NotCarry
        , -- 0xD5
          push read16RegisterDE
        , -- 0xD6
          opcodeSub read8Immediate
        , -- 0xD7
          rst 0x10
        , -- 0xD8
          ret IfCarry
        , -- 0xD9
          reti
        , -- 0xDA
          jp IfCarry read16Immediate
        , -- 0xDB
          lockUp --Illegal Opcode
        , -- 0xDC
          call IfCarry
        , -- 0xDD
          lockUp --Illegal Opcode
        , -- 0xDE
          opcodeSbc read8Immediate
        , -- 0xDF
          rst 0x18
        , -- 0xE0
          ld write8IndirectWord8Operand read8RegisterA
        , -- 0xE1
          pop write16RegisterHL
        , -- 0xE2
          ld write8IndirectC read8RegisterA
        , -- 0xE3
          lockUp --Illegal Opcode
        , -- 0xE4
          lockUp --Illegal Opcode
        , -- 0xE5
          push read16RegisterHL
        , -- 0xE6
          opcodeAnd read8Immediate
        , -- 0xE7
          rst 0x20
        , -- 0xE8
          addSPSignedImmediate
        , -- 0xE9
          jpIndirectHL
        , -- 0xEA
          ld write8IndirectWord16Operand read8RegisterA
        , -- 0xEB
          lockUp --Illegal Opcode
        , -- 0xEC
          lockUp --Illegal Opcode
        , -- 0xED
          lockUp --Illegal Opcode
        , -- 0xEE
          opcodeXor read8Immediate
        , -- 0xEF
          rst 0x28
        , -- 0xF0
          ld write8RegisterA read8IndirectWord8Operand
        , -- 0xF1
          pop write16RegisterAF
        , -- 0xF2
          ld write8RegisterA read8IndirectC
        , -- 0xF3
          di
        , -- 0xF4
          lockUp --Illegal Opcode
        , -- 0xF5
          push read8RegisterAF
        , -- 0xF6
          opcodeOr read8Immediate
        , -- 0xF7
          rst 0x30
        , -- 0xF8
          ldHLSPPlusSignedImmediate
        , -- 0xF9
          ldSPHL
        , -- 0xFA
          ld write8RegisterA read8IndirectWord16Operand
        , -- 0xFB
          ei
        , -- 0xFC
          lockUp --Illegal Opcode
        , -- 0xFD
          lockUp --Illegal Opcode
        , -- 0xFE
          cp read8Immediate
        , -- 0xFF
          rst38
        ]


prefixedOpcodes : Array Effect
prefixedOpcodes =
    Array.fromList
        [ -- 0x00
          opcodeRlc read8RegisterB write8RegisterB
        , -- 0x01
          opcodeRlc read8RegisterC write8RegisterC
        , -- 0x02
          opcodeRlc read8RegisterD write8RegisterD
        , -- 0x03
          opcodeRlc read8RegisterE write8RegisterE
        , -- 0x04
          opcodeRlc read8RegisterH write8RegisterH
        , -- 0x05
          opcodeRlc read8RegisterL write8RegisterL
        , -- 0x06
          opcodeRlc read8IndirectHL write8IndirectHL
        , -- 0x07
          opcodeRlc read8RegisterA write8RegisterA
        , -- 0x08
          opcodeRrc read8RegisterB write8RegisterB
        , -- 0x09
          opcodeRrc read8RegisterC write8RegisterC
        , -- 0x0A
          opcodeRrc read8RegisterD write8RegisterD
        , -- 0x0B
          opcodeRrc read8RegisterE write8RegisterE
        , -- 0x0C
          opcodeRrc read8RegisterH write8RegisterH
        , -- 0x0D
          opcodeRrc read8RegisterL write8RegisterL
        , -- 0x0E
          opcodeRrc read8IndirectHL write8IndirectHL
        , -- 0x0F
          opcodeRrc read8RegisterA write8RegisterA
        , -- 0x10
          opcodeRl read8RegisterB write8RegisterB
        , -- 0x11
          opcodeRl read8RegisterC write8RegisterC
        , -- 0x12
          opcodeRl read8RegisterD write8RegisterD
        , -- 0x13
          opcodeRl read8RegisterE write8RegisterE
        , -- 0x14
          opcodeRl read8RegisterH write8RegisterH
        , -- 0x15
          opcodeRl read8RegisterL write8RegisterL
        , -- 0x16
          opcodeRl read8IndirectHL write8IndirectHL
        , -- 0x17
          opcodeRl read8RegisterA write8RegisterA
        , -- 0x18
          opcodeRr read8RegisterB write8RegisterB
        , -- 0x19
          opcodeRr read8RegisterC write8RegisterC
        , -- 0x1A
          opcodeRr read8RegisterD write8RegisterD
        , -- 0x1B
          opcodeRr read8RegisterE write8RegisterE
        , -- 0x1C
          opcodeRr read8RegisterH write8RegisterH
        , -- 0x1D
          opcodeRr read8RegisterL write8RegisterL
        , -- 0x1E
          opcodeRr read8IndirectHL write8IndirectHL
        , -- 0x1F
          opcodeRr read8RegisterA write8RegisterA
        , -- 0x20
          opcodeSla read8RegisterB write8RegisterB
        , -- 0x21
          opcodeSla read8RegisterC write8RegisterC
        , -- 0x22
          opcodeSla read8RegisterD write8RegisterD
        , -- 0x23
          opcodeSla read8RegisterE write8RegisterE
        , -- 0x24
          opcodeSla read8RegisterH write8RegisterH
        , -- 0x25
          opcodeSla read8RegisterL write8RegisterL
        , -- 0x26
          opcodeSla read8IndirectHL write8IndirectHL
        , -- 0x27
          opcodeSla read8RegisterA write8RegisterA
        , -- 0x28
          opcodeSra read8RegisterB write8RegisterB
        , -- 0x29
          opcodeSra read8RegisterC write8RegisterC
        , -- 0x2A
          opcodeSra read8RegisterD write8RegisterD
        , -- 0x2B
          opcodeSra read8RegisterE write8RegisterE
        , -- 0x2C
          opcodeSra read8RegisterH write8RegisterH
        , -- 0x2D
          opcodeSra read8RegisterL write8RegisterL
        , -- 0x2E
          opcodeSra read8IndirectHL write8IndirectHL
        , -- 0x2F
          opcodeSra read8RegisterA write8RegisterA
        , -- 0x30
          opcodeSwap read8RegisterB write8RegisterB
        , -- 0x31
          opcodeSwap read8RegisterC write8RegisterC
        , -- 0x32
          opcodeSwap read8RegisterD write8RegisterD
        , -- 0x33
          opcodeSwap read8RegisterE write8RegisterE
        , -- 0x34
          opcodeSwap read8RegisterH write8RegisterH
        , -- 0x35
          opcodeSwap read8RegisterL write8RegisterL
        , -- 0x36
          opcodeSwap read8IndirectHL write8IndirectHL
        , -- 0x37
          opcodeSwap read8RegisterA write8RegisterA
        , -- 0x38
          opcodeSrl read8RegisterB write8RegisterB
        , -- 0x39
          opcodeSrl read8RegisterC write8RegisterC
        , -- 0x3A
          opcodeSrl read8RegisterD write8RegisterD
        , -- 0x3B
          opcodeSrl read8RegisterE write8RegisterE
        , -- 0x3C
          opcodeSrl read8RegisterH write8RegisterH
        , -- 0x3D
          opcodeSrl read8RegisterL write8RegisterL
        , -- 0x3E
          opcodeSrl read8IndirectHL write8IndirectHL
        , -- 0x3F
          opcodeSrl read8RegisterA write8RegisterA
        , -- 0x40
          opcodeBit 0 read8RegisterB
        , -- 0x41
          opcodeBit 0 read8RegisterC
        , -- 0x42
          opcodeBit 0 read8RegisterD
        , -- 0x43
          opcodeBit 0 read8RegisterE
        , -- 0x44
          opcodeBit 0 read8RegisterH
        , -- 0x45
          opcodeBit 0 read8RegisterL
        , -- 0x46
          opcodeBit 0 read8IndirectHL
        , -- 0x47
          opcodeBit 0 read8RegisterA
        , -- 0x48
          opcodeBit 1 read8RegisterB
        , -- 0x49
          opcodeBit 1 read8RegisterC
        , -- 0x4A
          opcodeBit 1 read8RegisterD
        , -- 0x4B
          opcodeBit 1 read8RegisterE
        , -- 0x4C
          opcodeBit 1 read8RegisterH
        , -- 0x4D
          opcodeBit 1 read8RegisterL
        , -- 0x4E
          opcodeBit 1 read8IndirectHL
        , -- 0x4F
          opcodeBit 1 read8RegisterA
        , -- 0x50
          opcodeBit 2 read8RegisterB
        , -- 0x51
          opcodeBit 2 read8RegisterC
        , -- 0x52
          opcodeBit 2 read8RegisterD
        , -- 0x53
          opcodeBit 2 read8RegisterE
        , -- 0x54
          opcodeBit 2 read8RegisterH
        , -- 0x55
          opcodeBit 2 read8RegisterL
        , -- 0x56
          opcodeBit 2 read8IndirectHL
        , -- 0x57
          opcodeBit 2 read8RegisterA
        , -- 0x58
          opcodeBit 3 read8RegisterB
        , -- 0x59
          opcodeBit 3 read8RegisterC
        , -- 0x5A
          opcodeBit 3 read8RegisterD
        , -- 0x5B
          opcodeBit 3 read8RegisterE
        , -- 0x5C
          opcodeBit 3 read8RegisterH
        , -- 0x5D
          opcodeBit 3 read8RegisterL
        , -- 0x5E
          opcodeBit 3 read8IndirectHL
        , -- 0x5F
          opcodeBit 3 read8RegisterA
        , -- 0x60
          opcodeBit 4 read8RegisterB
        , -- 0x61
          opcodeBit 4 read8RegisterC
        , -- 0x62
          opcodeBit 4 read8RegisterD
        , -- 0x63
          opcodeBit 4 read8RegisterE
        , -- 0x64
          opcodeBit 4 read8RegisterH
        , -- 0x65
          opcodeBit 4 read8RegisterL
        , -- 0x66
          opcodeBit 4 read8IndirectHL
        , -- 0x67
          opcodeBit 4 read8RegisterA
        , -- 0x68
          opcodeBit 5 read8RegisterB
        , -- 0x69
          opcodeBit 5 read8RegisterC
        , -- 0x6A
          opcodeBit 5 read8RegisterD
        , -- 0x6B
          opcodeBit 5 read8RegisterE
        , -- 0x6C
          opcodeBit 5 read8RegisterH
        , -- 0x6D
          opcodeBit 5 read8RegisterL
        , -- 0x6E
          opcodeBit 5 read8IndirectHL
        , -- 0x6F
          opcodeBit 5 read8RegisterA
        , -- 0x70
          opcodeBit 6 read8RegisterB
        , -- 0x71
          opcodeBit 6 read8RegisterC
        , -- 0x72
          opcodeBit 6 read8RegisterD
        , -- 0x73
          opcodeBit 6 read8RegisterE
        , -- 0x74
          opcodeBit 6 read8RegisterH
        , -- 0x75
          opcodeBit 6 read8RegisterL
        , -- 0x76
          opcodeBit 6 read8IndirectHL
        , -- 0x77
          opcodeBit 6 read8RegisterA
        , -- 0x78
          opcodeBit 7 read8RegisterB
        , -- 0x79
          opcodeBit 7 read8RegisterC
        , -- 0x7A
          opcodeBit 7 read8RegisterD
        , -- 0x7B
          opcodeBit 7 read8RegisterE
        , -- 0x7C
          opcodeBit 7 read8RegisterH
        , -- 0x7D
          opcodeBit 7 read8RegisterL
        , -- 0x7E
          opcodeBit 7 read8IndirectHL
        , -- 0x7F
          opcodeBit 7 read8RegisterA
        , -- 0x80
          opcodeRes 0 read8RegisterB write8RegisterB
        , -- 0x81
          opcodeRes 0 read8RegisterC write8RegisterC
        , -- 0x82
          opcodeRes 0 read8RegisterD write8RegisterD
        , -- 0x83
          opcodeRes 0 read8RegisterE write8RegisterE
        , -- 0x84
          opcodeRes 0 read8RegisterH write8RegisterH
        , -- 0x85
          opcodeRes 0 read8RegisterL write8RegisterL
        , -- 0x86
          opcodeRes 0 read8IndirectHL write8IndirectHL
        , -- 0x87
          opcodeRes 0 read8RegisterA write8RegisterA
        , -- 0x88
          opcodeRes 1 read8RegisterB write8RegisterB
        , -- 0x89
          opcodeRes 1 read8RegisterC write8RegisterC
        , -- 0x8A
          opcodeRes 1 read8RegisterD write8RegisterD
        , -- 0x8B
          opcodeRes 1 read8RegisterE write8RegisterE
        , -- 0x8C
          opcodeRes 1 read8RegisterH write8RegisterH
        , -- 0x8D
          opcodeRes 1 read8RegisterL write8RegisterL
        , -- 0x8E
          opcodeRes 1 read8IndirectHL write8IndirectHL
        , -- 0x8F
          opcodeRes 1 read8RegisterA write8RegisterA
        , -- 0x90
          opcodeRes 2 read8RegisterB write8RegisterB
        , -- 0x91
          opcodeRes 2 read8RegisterC write8RegisterC
        , -- 0x92
          opcodeRes 2 read8RegisterD write8RegisterD
        , -- 0x93
          opcodeRes 2 read8RegisterE write8RegisterE
        , -- 0x94
          opcodeRes 2 read8RegisterH write8RegisterH
        , -- 0x95
          opcodeRes 2 read8RegisterL write8RegisterL
        , -- 0x96
          opcodeRes 2 read8IndirectHL write8IndirectHL
        , -- 0x97
          opcodeRes 2 read8RegisterA write8RegisterA
        , -- 0x98
          opcodeRes 3 read8RegisterB write8RegisterB
        , -- 0x99
          opcodeRes 3 read8RegisterC write8RegisterC
        , -- 0x9A
          opcodeRes 3 read8RegisterD write8RegisterD
        , -- 0x9B
          opcodeRes 3 read8RegisterE write8RegisterE
        , -- 0x9C
          opcodeRes 3 read8RegisterH write8RegisterH
        , -- 0x9D
          opcodeRes 3 read8RegisterL write8RegisterL
        , -- 0x9E
          opcodeRes 3 read8IndirectHL write8IndirectHL
        , -- 0x9F
          opcodeRes 3 read8RegisterA write8RegisterA
        , -- 0xA0
          opcodeRes 4 read8RegisterB write8RegisterB
        , -- 0xA1
          opcodeRes 4 read8RegisterC write8RegisterC
        , -- 0xA2
          opcodeRes 4 read8RegisterD write8RegisterD
        , -- 0xA3
          opcodeRes 4 read8RegisterE write8RegisterE
        , -- 0xA4
          opcodeRes 4 read8RegisterH write8RegisterH
        , -- 0xA5
          opcodeRes 4 read8RegisterL write8RegisterL
        , -- 0xA6
          opcodeRes 4 read8IndirectHL write8IndirectHL
        , -- 0xA7
          opcodeRes 4 read8RegisterA write8RegisterA
        , -- 0xA8
          opcodeRes 5 read8RegisterB write8RegisterB
        , -- 0xA9
          opcodeRes 5 read8RegisterC write8RegisterC
        , -- 0xAA
          opcodeRes 5 read8RegisterD write8RegisterD
        , -- 0xAB
          opcodeRes 5 read8RegisterE write8RegisterE
        , -- 0xAC
          opcodeRes 5 read8RegisterH write8RegisterH
        , -- 0xAD
          opcodeRes 5 read8RegisterL write8RegisterL
        , -- 0xAE
          opcodeRes 5 read8IndirectHL write8IndirectHL
        , -- 0xAF
          opcodeRes 5 read8RegisterA write8RegisterA
        , -- 0xB0
          opcodeRes 6 read8RegisterB write8RegisterB
        , -- 0xB1
          opcodeRes 6 read8RegisterC write8RegisterC
        , -- 0xB2
          opcodeRes 6 read8RegisterD write8RegisterD
        , -- 0xB3
          opcodeRes 6 read8RegisterE write8RegisterE
        , -- 0xB4
          opcodeRes 6 read8RegisterH write8RegisterH
        , -- 0xB5
          opcodeRes 6 read8RegisterL write8RegisterL
        , -- 0xB6
          opcodeRes 6 read8IndirectHL write8IndirectHL
        , -- 0xB7
          opcodeRes 6 read8RegisterA write8RegisterA
        , -- 0xB8
          opcodeRes 7 read8RegisterB write8RegisterB
        , -- 0xB9
          opcodeRes 7 read8RegisterC write8RegisterC
        , -- 0xBA
          opcodeRes 7 read8RegisterD write8RegisterD
        , -- 0xBB
          opcodeRes 7 read8RegisterE write8RegisterE
        , -- 0xBC
          opcodeRes 7 read8RegisterH write8RegisterH
        , -- 0xBD
          opcodeRes 7 read8RegisterL write8RegisterL
        , -- 0xBE
          opcodeRes 7 read8IndirectHL write8IndirectHL
        , -- 0xBF
          opcodeRes 7 read8RegisterA write8RegisterA
        , -- 0xC0
          opcodeSet 0 read8RegisterB write8RegisterB
        , -- 0xC1
          opcodeSet 0 read8RegisterC write8RegisterC
        , -- 0xC2
          opcodeSet 0 read8RegisterD write8RegisterD
        , -- 0xC3
          opcodeSet 0 read8RegisterE write8RegisterE
        , -- 0xC4
          opcodeSet 0 read8RegisterH write8RegisterH
        , -- 0xC5
          opcodeSet 0 read8RegisterL write8RegisterL
        , -- 0xC6
          opcodeSet 0 read8IndirectHL write8IndirectHL
        , -- 0xC7
          opcodeSet 0 read8RegisterA write8RegisterA
        , -- 0xC8
          opcodeSet 1 read8RegisterB write8RegisterB
        , -- 0xC9
          opcodeSet 1 read8RegisterC write8RegisterC
        , -- 0xCA
          opcodeSet 1 read8RegisterD write8RegisterD
        , -- 0xCB
          opcodeSet 1 read8RegisterE write8RegisterE
        , -- 0xCC
          opcodeSet 1 read8RegisterH write8RegisterH
        , -- 0xCD
          opcodeSet 1 read8RegisterL write8RegisterL
        , -- 0xCE
          opcodeSet 1 read8IndirectHL write8IndirectHL
        , -- 0xCF
          opcodeSet 1 read8RegisterA write8RegisterA
        , -- 0xD0
          opcodeSet 2 read8RegisterB write8RegisterB
        , -- 0xD1
          opcodeSet 2 read8RegisterC write8RegisterC
        , -- 0xD2
          opcodeSet 2 read8RegisterD write8RegisterD
        , -- 0xD3
          opcodeSet 2 read8RegisterE write8RegisterE
        , -- 0xD4
          opcodeSet 2 read8RegisterH write8RegisterH
        , -- 0xD5
          opcodeSet 2 read8RegisterL write8RegisterL
        , -- 0xD6
          opcodeSet 2 read8IndirectHL write8IndirectHL
        , -- 0xD7
          opcodeSet 2 read8RegisterA write8RegisterA
        , -- 0xD8
          opcodeSet 3 read8RegisterB write8RegisterB
        , -- 0xD9
          opcodeSet 3 read8RegisterC write8RegisterC
        , -- 0xDA
          opcodeSet 3 read8RegisterD write8RegisterD
        , -- 0xDB
          opcodeSet 3 read8RegisterE write8RegisterE
        , -- 0xDC
          opcodeSet 3 read8RegisterH write8RegisterH
        , -- 0xDD
          opcodeSet 3 read8RegisterL write8RegisterL
        , -- 0xDE
          opcodeSet 3 read8IndirectHL write8IndirectHL
        , -- 0xDF
          opcodeSet 3 read8RegisterA write8RegisterA
        , -- 0xE0
          opcodeSet 4 read8RegisterB write8RegisterB
        , -- 0xE1
          opcodeSet 4 read8RegisterC write8RegisterC
        , -- 0xE2
          opcodeSet 4 read8RegisterD write8RegisterD
        , -- 0xE3
          opcodeSet 4 read8RegisterE write8RegisterE
        , -- 0xE4
          opcodeSet 4 read8RegisterH write8RegisterH
        , -- 0xE5
          opcodeSet 4 read8RegisterL write8RegisterL
        , -- 0xE6
          opcodeSet 4 read8IndirectHL write8IndirectHL
        , -- 0xE7
          opcodeSet 4 read8RegisterA write8RegisterA
        , -- 0xE8
          opcodeSet 5 read8RegisterB write8RegisterB
        , -- 0xE9
          opcodeSet 5 read8RegisterC write8RegisterC
        , -- 0xEA
          opcodeSet 5 read8RegisterD write8RegisterD
        , -- 0xEB
          opcodeSet 5 read8RegisterE write8RegisterE
        , -- 0xEC
          opcodeSet 5 read8RegisterH write8RegisterH
        , -- 0xED
          opcodeSet 5 read8RegisterL write8RegisterL
        , -- 0xEE
          opcodeSet 5 read8IndirectHL write8IndirectHL
        , -- 0xEF
          opcodeSet 5 read8RegisterA write8RegisterA
        , -- 0xF0
          opcodeSet 6 read8RegisterB write8RegisterB
        , -- 0xF1
          opcodeSet 6 read8RegisterC write8RegisterC
        , -- 0xF2
          opcodeSet 6 read8RegisterD write8RegisterD
        , -- 0xF3
          opcodeSet 6 read8RegisterE write8RegisterE
        , -- 0xF4
          opcodeSet 6 read8RegisterH write8RegisterH
        , -- 0xF5
          opcodeSet 6 read8RegisterL write8RegisterL
        , -- 0xF6
          opcodeSet 6 read8IndirectHL write8IndirectHL
        , -- 0xF7
          opcodeSet 6 read8RegisterA write8RegisterA
        , -- 0xF8
          opcodeSet 7 read8RegisterB write8RegisterB
        , -- 0xF9
          opcodeSet 7 read8RegisterC write8RegisterC
        , -- 0xFA
          opcodeSet 7 read8RegisterD write8RegisterD
        , -- 0xFB
          opcodeSet 7 read8RegisterE write8RegisterE
        , -- 0xFC
          opcodeSet 7 read8RegisterH write8RegisterH
        , -- 0xFD
          opcodeSet 7 read8RegisterL write8RegisterL
        , -- 0xFE
          opcodeSet 7 read8IndirectHL write8IndirectHL
        , -- 0xFF
          opcodeSet 7 read8RegisterA write8RegisterA
        ]



-- EMULATOR


emulateNextInstruction : GameBoy -> GameBoy
emulateNextInstruction gameBoy =
    let
        emulatedGameBoy =
            emulateInstruction gameBoy

        unappliedCycles =
            emulatedGameBoy.unappliedCycles + emulatedGameBoy.lastInstructionCycles
    in
    if unappliedCycles < emulatedGameBoy.cyclesToNextEvent && not emulatedGameBoy.joypad.triggeredInterrupt then
        setUnappliedCycles unappliedCycles emulatedGameBoy

    else
        catchUp emulatedGameBoy


{-| Moves the PPU, the timer and the sound on by the cycles they are behind and the last
instruction's, and asks for their interrupts.

This isn't done after every instruction, as most change nothing but how far along they are:
only once one of them draws, changes mode, makes a sample or overflows (cyclesToNextEvent).
Before anything is written to the timer or the sound, applyCycles moves them on.

-}
catchUp : GameBoy -> GameBoy
catchUp gameBoy =
    let
        cycles =
            gameBoy.unappliedCycles + gameBoy.lastInstructionCycles

        ppu =
            ppuEmulate cycles gameBoy.ppu

        timer =
            timerEmulate cycles gameBoy.timer

        apu =
            -- The frame sequencer changes the channels before the instruction's cycles move
            -- them on, so what was behind goes first.
            if gameBoy.apu.frameSequencerCounter <= cycles && gameBoy.unappliedCycles > 0 then
                apuEmulate gameBoy.lastInstructionCycles (apuEmulate gameBoy.unappliedCycles gameBoy.apu)

            else
                apuEmulate cycles gameBoy.apu

        ppuInterruptMask =
            case ppu.triggeredInterrupt of
                VBlankInterrupt ->
                    0x01

                HBlankInterrupt ->
                    0x02

                LineCompareInterrupt ->
                    0x02

                OamInterrupt ->
                    0x02

                NoInterrupt ->
                    0x00

        timerInterruptMask =
            if timer.triggeredInterrupt then
                0x04

            else
                0x00

        joypadInterruptMask =
            if gameBoy.joypad.triggeredInterrupt then
                0x10

            else
                0x00

        updatedInterruptFlag =
            gameBoy.cpu.interruptFlag
                |> Bitwise.or ppuInterruptMask
                |> Bitwise.or timerInterruptMask
                |> Bitwise.or joypadInterruptMask

        cpu =
            if updatedInterruptFlag == gameBoy.cpu.interruptFlag then
                gameBoy.cpu

            else
                setInterruptFlag updatedInterruptFlag gameBoy.cpu
    in
    setComponents
        cpu
        ppu
        timer
        apu
        (min (ppuCyclesToNextEvent ppu) (min (timerCyclesToNextEvent timer) (apuCyclesToNextEvent apu)))
        gameBoy


{-| Moves the PPU, the timer and the sound on to before the running instruction, in which
nothing happens (or catchUp would have run), so that writing to them acts at the right time.
-}
applyCycles : GameBoy -> GameBoy
applyCycles gameBoy =
    if gameBoy.unappliedCycles == 0 then
        setComponents gameBoy.cpu gameBoy.ppu gameBoy.timer gameBoy.apu 0 gameBoy

    else
        setComponents gameBoy.cpu
            (ppuEmulate gameBoy.unappliedCycles gameBoy.ppu)
            (timerEmulate gameBoy.unappliedCycles gameBoy.timer)
            (apuEmulate gameBoy.unappliedCycles gameBoy.apu)
            0
            gameBoy


emulateCycles : Int -> GameBoy -> GameBoy
emulateCycles cycles gameBoy =
    let
        skippedCycles =
            if gameBoy.cpu.halted then
                haltedCyclesToSkip cycles gameBoy

            else
                0

        skipped =
            if skippedCycles > 0 then
                setHaltedCycles (gameBoy.unappliedCycles + skippedCycles) gameBoy

            else
                gameBoy

        emulatedGameBoy =
            emulateNextInstruction skipped

        remainingCycles =
            cycles - max 1 (skippedCycles + emulatedGameBoy.lastInstructionCycles)
    in
    if isAstray gameBoy then
        -- Stopped, so that what led there can still be seen (crashReport).
        gameBoy

    else if remainingCycles <= 0 then
        skipped

    else
        emulateCycles remainingCycles emulatedGameBoy


{-| Whether the game is somewhere a working one never is: running video memory, sprite memory
or the hardware's registers, or about to push onto the cartridge's program or its switched off
RAM.
-}
isAstray : GameBoy -> Bool
isAstray gameBoy =
    let
        pc =
            gameBoy.cpu.pc

        sp =
            gameBoy.cpu.sp
    in
    if (pc >= 0x8000 && pc < 0xA000) || (pc >= 0xFE00 && pc < 0xFF80) then
        True

    else if (sp > 1 && sp <= 0x8000) || (sp > 0xA000 && sp <= 0xC000 && not gameBoy.cartridge.ramEnabled) then
        -- PUSH, CALL and RST.
        List.member
            (mmuReadWord8 gameBoy pc)
            [ 0xC4, 0xC5, 0xC7, 0xCC, 0xCD, 0xCF, 0xD4, 0xD5, 0xD7, 0xDC, 0xDF, 0xE5, 0xE7, 0xEF, 0xF5, 0xF7, 0xFF ]

    else
        False


{-| Nothing while a game runs as games do. When it has crashed (isAstray, or stopped for good on
an instruction there is none of), what is needed to find out why.
-}
crashReport : GameBoy -> Maybe (List String)
crashReport gameBoy =
    let
        pc =
            gameBoy.cpu.pc

        opcode =
            mmuReadWord8 gameBoy pc

        lockedUp =
            List.member opcode [ 0xD3, 0xDB, 0xDD, 0xE3, 0xE4, 0xEB, 0xEC, 0xED, 0xF4, 0xFC, 0xFD ]
                || (opcode == 0xFF && mmuReadWord8 gameBoy (pc + 1) == 0xFF)
    in
    if isAstray gameBoy || lockedUp then
        Just (crashLines gameBoy)

    else
        Nothing


crashLines : GameBoy -> List String
crashLines gameBoy =
    let
        { cpu, cartridge } =
            gameBoy

        read : Int -> Int
        read address =
            mmuReadWord8 gameBoy (Bitwise.and 0xFFFF address)

        hex : Int -> Int -> String
        hex digits value =
            String.padLeft digits '0' (String.toUpper (Hex.toString value))

        word : Int -> Int
        word address =
            read address + 256 * read (address + 1)

        words : Int -> Int -> String
        words from count =
            List.range 0 (count - 1) |> List.map (\i -> hex 4 (word (from + 2 * i))) |> String.join " "

        bytes : Int -> Int -> String
        bytes from count =
            List.range 0 (count - 1) |> List.map (\i -> hex 2 (read (from + i))) |> String.join " "

        -- What a stack that ran away has filled work RAM with.
        mostCommon : String
        mostCommon =
            List.range 0 0x0FFF
                |> List.foldl
                    (\i counts ->
                        Dict.update (word (0xC000 + Bitwise.and 1 cpu.sp + 2 * i))
                            (\count -> Just (Maybe.withDefault 0 count + 1))
                            counts
                    )
                    Dict.empty
                |> Dict.toList
                |> List.sortBy (\( _, count ) -> -count)
                |> List.take 6
                |> List.map (\( value, count ) -> hex 4 value ++ " x" ++ String.fromInt count)
                |> String.join ", "

        mode : Int
        mode =
            case cartridge.mbc1BankingMode of
                ROMBanking ->
                    0

                RAMBanking ->
                    1
    in
    [ "PC "
        ++ hex 4 cpu.pc
        ++ "  SP "
        ++ hex 4 cpu.sp
        ++ "  AF "
        ++ hex 4 cpu.af
        ++ "  BC "
        ++ hex 4 cpu.bc
        ++ "  DE "
        ++ hex 4 cpu.de
        ++ "  HL "
        ++ hex 4 cpu.hl
    , "ROM bank "
        ++ hex 2 cartridge.selectedRomBank
        ++ "  RAM bank "
        ++ hex 2 cartridge.selectedRamBank
        ++ "  mode "
        ++ String.fromInt mode
        ++ "  IE "
        ++ hex 2 cpu.interruptEnable
        ++ "  IF "
        ++ hex 2 cpu.interruptFlag
        ++ "  LY "
        ++ hex 2 gameBoy.ppu.line
    , "from PC-8: " ++ bytes (cpu.pc - 8) 8 ++ " | " ++ bytes cpu.pc 8
    , "stack: " ++ words cpu.sp 12
    , "at DFE0: " ++ words 0xDFE0 16
    , "common: " ++ mostCommon
    ]


{-| A halted CPU does nothing, 4 cycles at a time, until an interrupt is asked for. This is
how many of them can be passed over at once: up to the next event, and not past `cycles`.
-}
haltedCyclesToSkip : Int -> GameBoy -> Int
haltedCyclesToSkip cycles gameBoy =
    if
        Bitwise.and gameBoy.cpu.interruptFlag gameBoy.cpu.interruptEnable
            == 0x00
            && not gameBoy.joypad.triggeredInterrupt
    then
        max 0 (min (gameBoy.cyclesToNextEvent - gameBoy.unappliedCycles - 1) (cycles - 1) // 4 * 4)

    else
        0



-- Internal


emulateInstruction : Effect
emulateInstruction gameBoy =
    let
        gameBoyAfterInterruptHandling =
            handleNextInterrupt gameBoy
    in
    if not gameBoyAfterInterruptHandling.cpu.halted then
        let
            opcode =
                mmuReadWord8 gameBoyAfterInterruptHandling gameBoyAfterInterruptHandling.cpu.pc |> get

            gameBoyAfterOpcodeFetching =
                setCPUAndCycles
                    (writeRegisterPC (gameBoyAfterInterruptHandling.cpu.pc + 1) gameBoyAfterInterruptHandling.cpu)
                    4
                    gameBoyAfterInterruptHandling
        in
        opcode gameBoyAfterOpcodeFetching

    else
        setLastInstructionCycles 4 gameBoyAfterInterruptHandling


handleNextInterrupt : Effect
handleNextInterrupt ({ cpu } as gameBoy) =
    let
        filteredInterruptFlags =
            Bitwise.and cpu.interruptFlag cpu.interruptEnable
    in
    if filteredInterruptFlags > 0x00 then
        if cpu.interruptMasterEnable then
            if Bitwise.and bit0Mask filteredInterruptFlags == bit0Mask then
                -- VBlank
                performInterrupt 0x40 (Bitwise.xor bit0Mask cpu.interruptFlag) gameBoy

            else if Bitwise.and bit1Mask filteredInterruptFlags == bit1Mask then
                -- LCD Status
                performInterrupt 0x48 (Bitwise.xor bit1Mask cpu.interruptFlag) gameBoy

            else if Bitwise.and bit2Mask filteredInterruptFlags == bit2Mask then
                -- Timer Overflow
                performInterrupt 0x50 (Bitwise.xor bit2Mask cpu.interruptFlag) gameBoy

            else if Bitwise.and bit3Mask filteredInterruptFlags == bit3Mask then
                -- Serial
                performInterrupt 0x58 (Bitwise.xor bit3Mask cpu.interruptFlag) gameBoy

            else if Bitwise.and bit4Mask filteredInterruptFlags == bit4Mask then
                -- Joypad Press
                performInterrupt 0x60 (Bitwise.xor bit4Mask cpu.interruptFlag) gameBoy

            else
                gameBoy

        else
            setCPU (setHalted False gameBoy.cpu) gameBoy

    else
        gameBoy


performInterrupt : Int -> Int -> Effect
performInterrupt interruptServiceRoutineAddress modifiedInterruptFlag gameBoy =
    gameBoy
        |> setCPU (setInterruptData False modifiedInterruptFlag False gameBoy.cpu)
        |> push read16RegisterPC
        |> write16RegisterPC interruptServiceRoutineAddress
