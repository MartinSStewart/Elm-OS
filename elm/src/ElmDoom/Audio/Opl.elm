module ElmDoom.Audio.Opl exposing (Voice, Operator, Registers, sampleRate, init, keyOn, keyOff, setFrequency, setFeedback, setOperators, setLevels, render)

{-| The Yamaha YM3812 (OPL2), the chip on an AdLib or Sound Blaster card that DOS Doom's music
was played with: 9 voices, each two sine-like waves, of which one (the modulator) bends the
other (the carrier) or is added to it.

This gives what Nuked OPL3 (by Nuke.YKT, LGPL-2.1-or-later) gives, whose tables and steps it
follows, for what Doom's music uses: the chip in its OPL2 mode, without the rhythm mode. There
the voices have nothing to do with each other: all they share is a clock, which is the number of
the sample (`from` in `render`). So each is worked out on its own, for as many samples as it stays
the same.

@docs Voice, Operator, Registers, sampleRate, init, keyOn, keyOff, setFrequency, setFeedback, setOperators, setLevels, render

-}

import Bitwise
import FlatArray exposing (FlatArray)


{-| What the chip was told about one of its waves: its registers 0x20 (`tremolo`: also vibrato, how
it is held, and its multiple of the voice's frequency), 0x40 (`level`), 0x60 (`attack`, and decay),
0x80 (`sustain`, and release) and 0xE0 (`waveform`).
-}
type alias Registers =
    { tremolo : Int, attack : Int, sustain : Int, waveform : Int, level : Int }


{-| `envelope` is how quiet it is (0 to 511, in steps of 3/16 dB), plus 1024 times the part of its envelope it
is in (`attacking` and so on). `phase` is where in its wave it is, in 512ths of a 1024th.
`output` is the last sample, and `before` the one before that.
-}
type alias Operator =
    { registers : Registers, envelope : Int, phase : Int, output : Int, before : Int }


type alias Voice =
    { modulator : Operator
    , carrier : Operator

    -- The register pair 0xA0 and 0xB0's frequency: 10 bits, and which octave.
    , number : Int
    , block : Int
    , -- Register 0xC0
      feedback : Int
    , isOn : Bool
    }


{-| The chip's: 14.31818 MHz / 288.
-}
sampleRate : Int
sampleRate =
    49716


init : Voice
init =
    { modulator = silentOperator, carrier = silentOperator, number = 0, block = 0, feedback = 0, isOn = False }


silentOperator : Operator
silentOperator =
    { registers = { tremolo = 0, attack = 0, sustain = 0, waveform = 0, level = 0x3F }
    , envelope = 1024 * releasing + 511
    , phase = 0
    , output = 0
    , before = 0
    }


{-| Starts a note. One that was still on is let go of first, as the chip sees both.
-}
keyOn : Voice -> Voice
keyOn voice =
    let
        released : Voice
        released =
            keyOff voice
    in
    { released | isOn = True }


keyOff : Voice -> Voice
keyOff voice =
    { voice | isOn = False, modulator = release voice.modulator, carrier = release voice.carrier }


release : Operator -> Operator
release operator =
    { operator | envelope = 1024 * releasing + Bitwise.and 511 operator.envelope }


setFrequency : { number : Int, block : Int } -> Voice -> Voice
setFrequency { number, block } voice =
    { voice | number = number, block = block }


setFeedback : Int -> Voice -> Voice
setFeedback feedback voice =
    { voice | feedback = feedback }


setOperators : { modulator : Registers, carrier : Registers } -> Voice -> Voice
setOperators { modulator, carrier } voice =
    { voice | modulator = withRegisters modulator voice.modulator, carrier = withRegisters carrier voice.carrier }


withRegisters : Registers -> Operator -> Operator
withRegisters registers operator =
    { operator | registers = registers }


{-| Only the registers 0x40.
-}
setLevels : { modulator : Int, carrier : Int } -> Voice -> Voice
setLevels { modulator, carrier } voice =
    { voice | modulator = withLevel modulator voice.modulator, carrier = withLevel carrier voice.carrier }


withLevel : Int -> Operator -> Operator
withLevel level operator =
    let
        registers : Registers
        registers =
            operator.registers
    in
    { operator | registers = { registers | level = level } }



-- ENVELOPES


attacking : Int
attacking =
    0


decaying : Int
decaying =
    1


sustaining : Int
sustaining =
    2


releasing : Int
releasing =
    3


{-| An operator's registers worked out for the voice's note.
-}
type alias Shape =
    { -- How far the phase goes each sample, and in each of the 8 steps of a vibrato
      step : Int
    , vibrato : Maybe (FlatArray Int)
    , hasTremolo : Bool
    , -- Where its waveform starts in `waveforms`
      waveform : Int
    , quieter : Int
    , sustainLevel : Int
    , attack : Rate
    , decay : Rate
    , sustain : Rate
    , release : Rate
    }


type alias Rate =
    { isZero : Bool, high : Int, low : Int }


shapeOf : Voice -> Registers -> Shape
shapeOf voice registers =
    let
        bits : Int -> Int -> Int -> Int
        bits shift mask value =
            Bitwise.and mask (Bitwise.shiftRightZfBy shift value)

        keyScale : Int
        keyScale =
            -- The number's second highest bit, as the driver sets the chip's register 0x08 to 0x40.
            2 * voice.block + bits 8 1 voice.number

        rateOffset : Int
        rateOffset =
            if bits 4 1 registers.tremolo == 1 then
                keyScale

            else
                keyScale // 4

        rate : Int -> Rate
        rate value =
            let
                whole : Int
                whole =
                    rateOffset + 4 * value
            in
            { isZero = value == 0, high = min 15 (whole // 4), low = Bitwise.and 3 whole }

        multiple : Int
        multiple =
            FlatArray.get (Bitwise.and 15 registers.tremolo) multiples |> Maybe.withDefault 1

        stepOf : Int -> Int
        stepOf number =
            number * 2 ^ voice.block // 2 * multiple // 2

        decayRelease : Int
        decayRelease =
            Bitwise.and 15 registers.sustain
    in
    { step = stepOf voice.number
    , vibrato =
        if bits 6 1 registers.tremolo == 1 then
            Just (FlatArray.initialize 8 (\position -> stepOf (voice.number + vibratoAt position voice.number)))

        else
            Nothing
    , hasTremolo = bits 7 1 registers.tremolo == 1
    , waveform = 1024 * Bitwise.and 3 registers.waveform
    , quieter =
        4
            * Bitwise.and 63 registers.level
            + Bitwise.shiftRightZfBy
                (case bits 6 3 registers.level of
                    0 ->
                        8

                    1 ->
                        1

                    2 ->
                        2

                    _ ->
                        0
                )
                (max
                    0
                    (4
                        * (FlatArray.get (voice.number // 64) keyScaleLevels |> Maybe.withDefault 0)
                        - 32
                        * (8 - voice.block)
                    )
                )
    , sustainLevel =
        case bits 4 15 registers.sustain of
            15 ->
                31

            level ->
                level
    , attack = rate (bits 4 15 registers.attack)
    , decay = rate (Bitwise.and 15 registers.attack)
    , sustain =
        rate
            (if bits 5 1 registers.tremolo == 1 then
                0

             else
                decayRelease
            )
    , release = rate decayRelease
    }


{-| How much a vibrato changes a frequency number at one of its 8 steps.
-}
vibratoAt : Int -> Int -> Int
vibratoAt position number =
    let
        range : Int
        range =
            Bitwise.and 7 (number // 128)
    in
    case position of
        1 ->
            range // 2 // 2

        2 ->
            range // 2

        3 ->
            range // 2 // 2

        5 ->
            -(range // 2 // 2)

        6 ->
            -(range // 2)

        7 ->
            -(range // 2 // 2)

        _ ->
            0


multiples : FlatArray Int
multiples =
    FlatArray.fromList [ 1, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 20, 24, 24, 30, 30 ]


keyScaleLevels : FlatArray Int
keyScaleLevels =
    FlatArray.fromList [ 0, 32, 40, 45, 48, 51, 53, 55, 56, 58, 59, 60, 61, 62, 63, 64 ]


{-| An operator's envelope after a sample. The slower rates only do something in every so many
samples, when the chip's clock (`time`) has enough zeros at its end.
-}
nextEnvelope : Shape -> Bool -> Int -> Int -> Int
nextEnvelope shape isOn time envelope =
    let
        level : Int
        level =
            Bitwise.and 511 envelope

        part : Int
        part =
            Bitwise.shiftRightZfBy 10 envelope
    in
    if isOn && part == releasing then
        -- The note starts, from as loud as the one before it still was.
        if shape.attack.high == 15 then
            1024 * attacking

        else
            1024 * attacking + level

    else if part == attacking then
        if level == 0 then
            1024 * decaying

        else if shape.attack.high == 15 then
            envelope

        else
            let
                shift : Int
                shift =
                    shiftNow shape.attack time
            in
            if shift > 0 then
                envelope + Bitwise.and 511 (level + Bitwise.shiftRightBy (4 - shift) (-1 - level)) - level

            else
                envelope

    else if level >= 504 then
        -- Silent.
        if part == decaying && Bitwise.shiftRightZfBy 4 level == shape.sustainLevel then
            1024 * sustaining + 511

        else
            1024 * part + 511

    else if part == decaying then
        if Bitwise.shiftRightZfBy 4 level == shape.sustainLevel then
            1024 * sustaining + level

        else
            quieterBy (shiftNow shape.decay time) envelope

    else if part == sustaining then
        quieterBy (shiftNow shape.sustain time) envelope

    else
        quieterBy (shiftNow shape.release time) envelope


quieterBy : Int -> Int -> Int
quieterBy shift envelope =
    if shift > 0 then
        envelope + Bitwise.shiftLeftBy (shift - 1) 1

    else
        envelope


shiftNow : Rate -> Int -> Int
shiftNow rate time =
    if rate.isZero then
        0

    else
        let
            isOdd : Bool
            isOdd =
                Bitwise.and 1 time == 1

            clock : Int
            clock =
                Bitwise.and 8191 (max 0 ((time - 2 - Bitwise.and 1 time) // 2))
        in
        if rate.high < 12 then
            if isOdd then
                case rate.high + zerosAfter clock of
                    12 ->
                        1

                    13 ->
                        Bitwise.shiftRightZfBy 1 rate.low

                    14 ->
                        Bitwise.and 1 rate.low

                    _ ->
                        0

            else
                0

        else
            let
                more : Int
                more =
                    case Bitwise.and 3 clock of
                        0 ->
                            if rate.low > 0 then
                                1

                            else
                                0

                        1 ->
                            if rate.low == 3 then
                                1

                            else
                                0

                        2 ->
                            if rate.low >= 2 then
                                1

                            else
                                0

                        _ ->
                            0

                shift : Int
                shift =
                    min 3 (Bitwise.and 3 rate.high + more)
            in
            if shift == 0 then
                if isOdd then
                    1

                else
                    0

            else
                shift


{-| One more than the zeros at the end of the clock's 13 bits, and 0 when they are all zero.
-}
zerosAfter : Int -> Int
zerosAfter clock =
    if clock == 0 then
        0

    else
        zerosHelper 1 clock


zerosHelper : Int -> Int -> Int
zerosHelper count clock =
    if count > 13 || Bitwise.and 1 clock == 1 then
        count

    else
        zerosHelper (count + 1) (Bitwise.shiftRightZfBy 1 clock)



-- WAVES


{-| The first four waveforms, 1024 steps each: how quiet they are there, in 256ths of a halving, and plus 0x8000 where they
are negative. The chip has a quarter of a sine as such logarithms, so that it can multiply by adding.
-}
waveforms : FlatArray Int
waveforms =
    let
        quarter : Int -> Int
        quarter i =
            round (-256 * logBase 2 (sin ((toFloat i + 0.5) * pi / 512)))

        half : Int -> Int
        half i =
            if i < 256 then
                quarter i

            else
                quarter (511 - i)
    in
    FlatArray.initialize 4096
        (\at ->
            let
                i : Int
                i =
                    Bitwise.and 1023 at
            in
            case at // 1024 of
                0 ->
                    if i < 512 then
                        half i

                    else
                        0x8000 + half (i - 512)

                1 ->
                    if i < 512 then
                        half i

                    else
                        0x1000

                2 ->
                    half (Bitwise.and 511 i)

                _ ->
                    if Bitwise.and 256 i == 0 then
                        quarter (Bitwise.and 255 i)

                    else
                        0x1000
        )


{-| Back from the logarithms.
-}
powers : FlatArray Int
powers =
    FlatArray.initialize 256 (\i -> 2 * round (1024 * 2 ^ (toFloat (255 - i) / 256)))


{-| A waveform at a phase, this much quieter (in the envelope's steps).
-}
wave : Int -> Int -> Int -> Int
wave waveform phase quieter =
    let
        at : Int
        at =
            FlatArray.get (waveform + Bitwise.and 1023 phase) waveforms |> Maybe.withDefault 0

        level : Int
        level =
            min 0x1FFF (Bitwise.and 0x7FFF at + 8 * quieter)

        size : Int
        size =
            Bitwise.shiftRightZfBy
                (Bitwise.shiftRightZfBy 8 level)
                (FlatArray.get (Bitwise.and 255 level) powers |> Maybe.withDefault 0)
    in
    if at >= 0x8000 then
        -1 - size

    else
        size



-- RENDERING


{-| The voice's next `count` samples, the last first, and the voice after them. `from` is the first one's
number since the chip was started. Nothing for a voice that is silent.
-}
render : { from : Int, count : Int } -> Voice -> Maybe ( List Int, Voice )
render { from, count } voice =
    if not voice.isOn && isSilent voice.modulator && isSilent voice.carrier then
        Nothing

    else
        let
            modulator : Operator
            modulator =
                voice.modulator

            carrier : Operator
            carrier =
                voice.carrier
        in
        renderHelper
            { modulator = shapeOf voice modulator.registers
            , carrier = shapeOf voice carrier.registers
            , feedback =
                case Bitwise.and 7 (voice.feedback // 2) of
                    0 ->
                        -- Shifts what is at most 13 bits out.
                        31

                    feedback ->
                        9 - feedback
            , isAdded = Bitwise.and 1 voice.feedback == 1
            , voice = voice
            }
            count
            from
            modulator.envelope
            modulator.phase
            modulator.output
            modulator.before
            carrier.envelope
            carrier.phase
            []
            |> Just


isSilent : Operator -> Bool
isSilent operator =
    Bitwise.and 511 operator.envelope >= 504


type alias Playing =
    { modulator : Shape, carrier : Shape, feedback : Int, isAdded : Bool, voice : Voice }


{-| All that changes from sample to sample is an argument of its own, as this is what takes the time.
-}
renderHelper : Playing -> Int -> Int -> Int -> Int -> Int -> Int -> Int -> Int -> List Int -> ( List Int, Voice )
renderHelper playing left time envelope1 phase1 output1 before1 envelope2 phase2 done =
    if left <= 0 then
        let
            voice : Voice
            voice =
                playing.voice

            modulator : Operator
            modulator =
                voice.modulator

            carrier : Operator
            carrier =
                voice.carrier
        in
        ( done
        , { voice
            | modulator = { modulator | envelope = envelope1, phase = phase1, output = output1, before = before1 }
            , carrier = { carrier | envelope = envelope2, phase = phase2 }
          }
        )

    else
        let
            isOn : Bool
            isOn =
                playing.voice.isOn

            modulated : Int
            modulated =
                if playing.feedback == 31 then
                    0

                else
                    Bitwise.shiftRightBy playing.feedback (output1 + before1)

            newOutput1 : Int
            newOutput1 =
                wave
                    playing.modulator.waveform
                    (Bitwise.shiftRightZfBy 9 phase1 + modulated)
                    (loudness playing.modulator time envelope1)

            newOutput2 : Int
            newOutput2 =
                wave playing.carrier.waveform
                    (Bitwise.shiftRightZfBy 9 phase2
                        + (if playing.isAdded then
                            0

                           else
                            newOutput1
                          )
                    )
                    (loudness playing.carrier time envelope2)
        in
        renderHelper playing
            (left - 1)
            (time + 1)
            (nextEnvelope playing.modulator isOn time envelope1)
            (nextPhase playing.modulator isOn time envelope1 phase1)
            newOutput1
            output1
            (nextEnvelope playing.carrier isOn time envelope2)
            (nextPhase playing.carrier isOn time envelope2 phase2)
            ((if playing.isAdded then
                newOutput1 + newOutput2

              else
                newOutput2
             )
                :: done
            )


loudness : Shape -> Int -> Int -> Int
loudness shape time envelope =
    Bitwise.and 511 envelope
        + shape.quieter
        + (if shape.hasTremolo then
            let
                position : Int
                position =
                    modBy 210 (time // 64)
            in
            if position < 105 then
                position // 16

            else
                (210 - position) // 16

           else
            0
          )


{-| 19 bits are kept: what is over them comes round to the same place in the wave.
-}
nextPhase : Shape -> Bool -> Int -> Int -> Int -> Int
nextPhase shape isOn time envelope phase =
    let
        step : Int
        step =
            case shape.vibrato of
                Just steps ->
                    FlatArray.get (Bitwise.and 7 (time // 1024)) steps |> Maybe.withDefault shape.step

                Nothing ->
                    shape.step
    in
    if isOn && Bitwise.shiftRightZfBy 10 envelope == releasing then
        -- The note starts.
        Bitwise.and 0x0007FFFF step

    else
        Bitwise.and 0x0007FFFF (phase + step)
