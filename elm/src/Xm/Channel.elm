module Xm.Channel exposing (Channel, Wave, Position, Sounding, Context, init, startRow, continueRow)

{-| What one channel of an XM song does in a tick (there are some 50 a second): its notes, slides,
vibratos, envelopes and so on.

XM has no other definition than what FastTracker 2 does, and songs are written by ear, so this follows
it closely, also where it looks odd (such as arpeggios going backwards).

@docs Channel, Wave, Position, Sounding, Context, init, startRow, continueRow

-}

import Bitwise
import FlatArray exposing (FlatArray)
import Xm.File


{-| What a channel remembers from tick to tick. Many effects with a parameter of 0 use the last one
that wasn't: those are kept here, each effect's own.

Volumes are from 0 to 64, and panning from 0 (left) to 255. A period is smaller the higher the
pitch: a semitone is 64 when they are linear.

-}
type alias Channel =
    { cell : Xm.File.Cell
    , instrumentNumber : Int
    , instrument : Xm.File.Instrument
    , sample : Xm.File.Sample
    , note : Int
    , finetune : Int

    -- The pitch slides change, and the one heard, which vibrato and arpeggio change
    , period : Int
    , heardPeriod : Int
    , volume : Int
    , heardVolume : Int
    , pan : Int
    , -- The sample's own, which naming an instrument goes back to
      sampleVolume : Int
    , samplePan : Int
    , slideTarget : Int
    , slideSpeed : Int
    , bySemitones : Bool
    , vibrato : Wave
    , tremolo : Wave
    , slideUp : Int
    , slideDown : Int
    , fineUp : Int
    , fineDown : Int
    , extraFineUp : Int
    , extraFineDown : Int
    , volumeSlide : Int
    , fineVolumeUp : Int
    , fineVolumeDown : Int
    , globalSlide : Int
    , panSlide : Int
    , offset : Int
    , retrigSpeed : Int
    , retrigVolume : Int
    , retrigCount : Int
    , tremor : Int
    , tremorOn : Bool
    , tremorLeft : Int
    , keyOff : Bool
    , fade : Int
    , fadeSpeed : Int
    , volumeEnvelope : Position
    , panEnvelope : Position
    , vibratoPosition : Int
    , vibratoAmount : Int
    , vibratoSweep : Int
    , -- What the tick changed: a note started, this far into its sample; and whether its volume
      -- should change at once instead of over the tick
      started : Maybe Int
    , quick : Bool
    }


{-| A vibrato or tremolo: `form` is 0 for a sine, 1 for a ramp and others for a square, and with 4
added it carries on over new notes. `position` is from 0 to 255.
-}
type alias Wave =
    { position : Int, speed : Int, depth : Int, form : Int }


{-| Where in an envelope a channel is: the tick, the point it is on its way to, and the value, which
changes by `slope` a tick (both in 256ths).
-}
type alias Position =
    { tick : Int, point : Int, value : Int, slope : Int }


{-| How a channel sounds for a tick: `frequency` samples a second, and how loud (0 to 1).
-}
type alias Sounding =
    { frequency : Float, volume : Float, pan : Int }


{-| `tick` counts from 0 at the row's start.
-}
type alias Context =
    { linear : Bool, speed : Int, tick : Int }


init : Channel
init =
    { cell = { note = 0, instrument = 0, volume = 0, effect = 0, param = 0 }
    , instrumentNumber = 0
    , instrument = Xm.File.noInstrument
    , sample = Xm.File.noSample
    , note = 0
    , finetune = 0
    , period = 0
    , heardPeriod = 0
    , volume = 0
    , heardVolume = 0
    , pan = 128
    , sampleVolume = 0
    , samplePan = 128
    , slideTarget = 0
    , slideSpeed = 0
    , bySemitones = False
    , vibrato = { position = 0, speed = 0, depth = 0, form = 0 }
    , tremolo = { position = 0, speed = 0, depth = 0, form = 0 }
    , slideUp = 0
    , slideDown = 0
    , fineUp = 0
    , fineDown = 0
    , extraFineUp = 0
    , extraFineDown = 0
    , volumeSlide = 0
    , fineVolumeUp = 0
    , fineVolumeDown = 0
    , globalSlide = 0
    , panSlide = 0
    , offset = 0
    , retrigSpeed = 0
    , retrigVolume = 0
    , retrigCount = 0
    , tremor = 0
    , tremorOn = False
    , tremorLeft = 0
    , keyOff = False
    , fade = fullFade
    , fadeSpeed = 0
    , volumeEnvelope = envelopeStart
    , panEnvelope = envelopeStart
    , vibratoPosition = 0
    , vibratoAmount = 0
    , vibratoSweep = 0
    , started = Nothing
    , quick = False
    }


fullFade : Int
fullFade =
    32768


envelopeStart : Position
envelopeStart =
    { tick = -1, point = 0, value = 0, slope = 0 }


keyOffNote : Int
keyOffNote =
    97



-- PERIODS


noteToPeriod : Bool -> Int -> Int -> Int
noteToPeriod linear finetune note =
    if linear then
        7680 - 64 * note - 4 * finetune

    else
        round
            (toFloat (FlatArray.get (modBy 12 note) amigaPeriods |> Maybe.withDefault 1)
                * 32
                * 2
                ^ (-(toFloat (note // 12)) - toFloat finetune / 192)
            )


{-| The periods of an octave's notes. The Amiga's are whole numbers, so they are a bit out of tune, and
songs that use them sound that way.
-}
amigaPeriods : FlatArray Int
amigaPeriods =
    FlatArray.fromList [ 856, 808, 762, 720, 678, 640, 604, 570, 538, 508, 480, 453 ]


{-| The period some semitones above the note nearest to this one (the lower of two as near).
-}
semitonesAbove : Bool -> Channel -> Int -> Int
semitonesAbove linear channel semitones =
    let
        note : Int
        note =
            if linear then
                ceiling (toFloat (7680 - channel.period - 4 * channel.finetune) / 64 - 0.5)

            else
                ceiling (47.5 + 12 * logBase 2 (1712 / toFloat (max 1 channel.period)) - toFloat channel.finetune / 16)
    in
    max 1 (noteToPeriod linear channel.finetune (min 119 (note + semitones)))


frequencyOf : Bool -> Int -> Float
frequencyOf linear period =
    if period <= 0 then
        0

    else if linear then
        8363 * 2 ^ (toFloat (4608 - period) / 768)

    else
        8363 * 1712 / toFloat period



-- NOTES


{-| Starts a note with the channel's instrument, or for 0 the last note again.
-}
trigger : Bool -> Xm.File.Cell -> FlatArray Xm.File.Instrument -> Int -> Channel -> Channel
trigger linear cell instruments newNote channel =
    let
        note : Int
        note =
            if newNote == 0 then
                channel.note

            else
                newNote
    in
    if note == keyOffNote then
        releaseKey channel

    else if note == 0 then
        channel

    else
        let
            instrument : Xm.File.Instrument
            instrument =
                FlatArray.get (channel.instrumentNumber - 1) instruments |> Maybe.withDefault Xm.File.noInstrument

            sample : Xm.File.Sample
            sample =
                FlatArray.get (note - 1) instrument.keymap
                    |> Maybe.andThen (\index -> FlatArray.get index instrument.samples)
                    |> Maybe.withDefault Xm.File.noSample

            pitch : Int
            pitch =
                note - 1 + sample.relativeNote

            finetune : Int
            finetune =
                if cell.effect == 0x0E && cell.param // 16 == 5 then
                    2 * modBy 16 cell.param - 16

                else
                    sample.finetune

            offset : Int
            offset =
                if cell.effect == 9 && cell.param > 0 then
                    cell.param

                else
                    channel.offset

            period : Int
            period =
                noteToPeriod linear finetune pitch
        in
        if pitch < 0 || pitch >= 119 then
            { channel | note = note, instrument = instrument, sample = sample }

        else
            { channel
                | note = note
                , instrument = instrument
                , sample = sample
                , finetune = finetune
                , sampleVolume = sample.volume
                , samplePan = sample.pan
                , period = period
                , heardPeriod = period
                , offset = offset
                , started =
                    Just
                        (if cell.effect == 9 then
                            256 * offset

                         else
                            0
                        )
                , quick = True
            }


{-| The volume and panning the sample has of its own.
-}
resetVolume : Channel -> Channel
resetVolume channel =
    { channel
        | volume = channel.sampleVolume
        , heardVolume = channel.sampleVolume
        , pan = channel.samplePan
        , quick = True
    }


{-| Starts the envelopes, the vibrato and so on again.
-}
restartInstrument : Channel -> Channel
restartInstrument channel =
    let
        amount : Int
        amount =
            256 * channel.instrument.vibratoDepth

        sweeps : Bool
        sweeps =
            channel.instrument.vibratoSweep > 0
    in
    { channel
        | vibrato = restartWave channel.vibrato
        , tremolo = restartWave channel.tremolo
        , retrigCount = 0
        , tremorOn = False
        , tremorLeft = 0
        , keyOff = False
        , fade = fullFade
        , fadeSpeed = channel.instrument.fadeout
        , volumeEnvelope = envelopeStart
        , panEnvelope = envelopeStart
        , vibratoPosition = 0
        , vibratoAmount =
            if sweeps then
                0

            else
                amount
        , vibratoSweep =
            if sweeps then
                amount // channel.instrument.vibratoSweep

            else
                0
    }


restartWave : Wave -> Wave
restartWave wave =
    if Bitwise.and 4 wave.form == 0 then
        { wave | position = 0 }

    else
        wave


releaseKey : Channel -> Channel
releaseKey channel =
    let
        released : Channel
        released =
            { channel | keyOff = True }
    in
    case channel.instrument.volumeEnvelope of
        Just envelope ->
            { released | volumeEnvelope = releaseEnvelope envelope channel.volumeEnvelope }

        Nothing ->
            { released | volume = 0, heardVolume = 0, quick = True }


{-| An envelope that has stayed at a point goes on from there.
-}
releaseEnvelope : Xm.File.Envelope -> Position -> Position
releaseEnvelope envelope position =
    case FlatArray.get position.point envelope.points of
        Just ( time, _ ) ->
            if position.tick >= time then
                { position | tick = time - 1 }

            else
                position

        Nothing ->
            position


{-| Aims a slide to this row's note, instead of starting it.
-}
aimSlide : Bool -> Channel -> Channel
aimSlide linear channel =
    let
        cell : Xm.File.Cell
        cell =
            channel.cell

        aimed : Channel
        aimed =
            if cell.note == 0 then
                channel

            else if cell.note == keyOffNote then
                releaseKey channel

            else
                let
                    pitch : Int
                    pitch =
                        cell.note - 1 + channel.sample.relativeNote
                in
                if pitch < 0 || pitch >= 120 then
                    channel

                else
                    { channel | slideTarget = noteToPeriod linear channel.finetune pitch }
    in
    if cell.instrument > 0 then
        withInstrument cell aimed

    else
        aimed


withInstrument : Xm.File.Cell -> Channel -> Channel
withInstrument cell channel =
    if cell.note == keyOffNote then
        resetVolume channel

    else
        restartInstrument (resetVolume channel)



-- A ROW'S FIRST TICK


{-| The first tick of a row: its note, and the effects that happen once. The Int is the whole song's
volume (0 to 64), which any channel can change.
-}
startRow : Context -> FlatArray Xm.File.Instrument -> Xm.File.Cell -> Int -> Channel -> ( Channel, Int, Sounding )
startRow context instruments cell globalVolume before =
    let
        -- What the last row's arpeggio or vibrato did to the pitch ends with it.
        settled : Bool
        settled =
            if before.cell.effect == 0 then
                before.cell.param > 0

            else
                (before.cell.effect == 4 || before.cell.effect == 6) && cell.effect /= 4 && cell.effect /= 6

        channel : Channel
        channel =
            { before
                | cell = cell
                , started = Nothing
                , quick = False
                , heardPeriod =
                    if settled then
                        before.period

                    else
                        before.heardPeriod
                , instrumentNumber =
                    if cell.instrument > 0 then
                        cell.instrument

                    else
                        before.instrumentNumber
            }
    in
    if cell.effect == 0x0E && cell.param > 0xD0 && cell.param <= 0xDF then
        -- A delayed note: `continueRow` starts it.
        finish context globalVolume channel

    else
        let
            ( after, volumeAfter ) =
                noteOf context instruments cell channel
                    |> volumeAtStart cell.volume
                    |> effectAtStart context instruments cell globalVolume
        in
        finish context volumeAfter after


noteOf : Context -> FlatArray Xm.File.Instrument -> Xm.File.Cell -> Channel -> Channel
noteOf context instruments cell channel =
    let
        isRetrig : Bool
        isRetrig =
            cell.effect == 0x0E && cell.param == 0x90
    in
    if not isRetrig && cell.volume >= 0xF0 then
        aimSlide context.linear
            (if cell.volume > 0xF0 then
                { channel | slideSpeed = 64 * (cell.volume - 0xF0) }

             else
                channel
            )

    else if not isRetrig && (cell.effect == 3 || cell.effect == 5) then
        aimSlide context.linear
            (if cell.effect == 3 && cell.param > 0 then
                { channel | slideSpeed = 4 * cell.param }

             else
                channel
            )

    else if not isRetrig && cell.effect == 0x14 && cell.param == 0 then
        if cell.instrument > 0 then
            resetVolume (releaseKey channel)

        else
            releaseKey channel

    else
        let
            started : Channel
            started =
                if cell.note == 0 && not isRetrig then
                    channel

                else
                    trigger context.linear cell instruments cell.note channel
        in
        if cell.instrument > 0 then
            withInstrument cell started

        else
            started


setVolume : Int -> Channel -> Channel
setVolume volume channel =
    { channel | volume = clamp 0 64 volume, heardVolume = clamp 0 64 volume, quick = True }


{-| The effects in the volume column that happen once. Its highest digit says which.
-}
volumeAtStart : Int -> Channel -> Channel
volumeAtStart volume channel =
    let
        param : Int
        param =
            modBy 16 volume
    in
    if volume >= 0x10 && volume <= 0x5F then
        setVolume (volume - 0x10) channel

    else
        case volume // 16 of
            8 ->
                setVolume (channel.volume - param) channel

            9 ->
                setVolume (channel.volume + param) channel

            0x0A ->
                { channel | vibrato = setSpeed param channel.vibrato }

            0x0C ->
                { channel | pan = 16 * param, quick = True }

            _ ->
                channel


setSpeed : Int -> Wave -> Wave
setSpeed speed wave =
    if speed > 0 then
        { wave | speed = 4 * speed }

    else
        wave


setDepth : Int -> Wave -> Wave
setDepth depth wave =
    if depth > 0 then
        { wave | depth = depth }

    else
        wave


{-| A parameter, or for 0 the last one there was.
-}
orLast : Int -> Int -> Int
orLast last param =
    if param > 0 then
        param

    else
        last


setPeriod : Int -> Channel -> Channel
setPeriod period channel =
    let
        clamped : Int
        clamped =
            clamp 1 31999 period
    in
    { channel | period = clamped, heardPeriod = clamped }


effectAtStart : Context -> FlatArray Xm.File.Instrument -> Xm.File.Cell -> Int -> Channel -> ( Channel, Int )
effectAtStart context instruments cell globalVolume channel =
    case cell.effect of
        0x08 ->
            ( { channel | pan = cell.param, quick = True }, globalVolume )

        0x0C ->
            ( setVolume cell.param channel, globalVolume )

        0x0E ->
            ( extendedAtStart (cell.param // 16) (modBy 16 cell.param) channel, globalVolume )

        0x10 ->
            ( channel, min 64 cell.param )

        0x15 ->
            ( { channel
                | volumeEnvelope = jumpEnvelope cell.param channel.instrument.volumeEnvelope channel.volumeEnvelope
                , panEnvelope =
                    -- FastTracker 2 looks at the wrong envelope here
                    if (channel.instrument.volumeEnvelope |> Maybe.andThen .sustain) /= Nothing then
                        jumpEnvelope cell.param channel.instrument.panEnvelope channel.panEnvelope

                    else
                        channel.panEnvelope
              }
            , globalVolume
            )

        0x1B ->
            let
                remembered : Channel
                remembered =
                    { channel
                        | retrigSpeed = orLast channel.retrigSpeed (modBy 16 cell.param)
                        , retrigVolume = orLast channel.retrigVolume (cell.param // 16)
                    }
            in
            ( if cell.volume == 0 then
                retrig context instruments remembered

              else
                remembered
            , globalVolume
            )

        0x21 ->
            ( case cell.param // 16 of
                1 ->
                    let
                        by : Int
                        by =
                            orLast channel.extraFineUp (modBy 16 cell.param)
                    in
                    setPeriod (channel.period - by) { channel | extraFineUp = by }

                2 ->
                    let
                        by : Int
                        by =
                            orLast channel.extraFineDown (modBy 16 cell.param)
                    in
                    setPeriod (channel.period + by) { channel | extraFineDown = by }

                _ ->
                    channel
            , globalVolume
            )

        _ ->
            ( channel, globalVolume )


{-| Effect E, whose parameter's high digit says which it is.
-}
extendedAtStart : Int -> Int -> Channel -> Channel
extendedAtStart which param channel =
    case which of
        1 ->
            let
                by : Int
                by =
                    orLast channel.fineUp param
            in
            setPeriod (channel.period - 4 * by) { channel | fineUp = by }

        2 ->
            let
                by : Int
                by =
                    orLast channel.fineDown param
            in
            setPeriod (channel.period + 4 * by) { channel | fineDown = by }

        3 ->
            { channel | bySemitones = param /= 0 }

        4 ->
            let
                vibrato : Wave
                vibrato =
                    channel.vibrato
            in
            { channel | vibrato = { vibrato | form = param } }

        7 ->
            let
                tremolo : Wave
                tremolo =
                    channel.tremolo
            in
            { channel | tremolo = { tremolo | form = param } }

        0x0A ->
            let
                by : Int
                by =
                    orLast channel.fineVolumeUp param
            in
            setVolume (channel.volume + by) { channel | fineVolumeUp = by }

        0x0B ->
            let
                by : Int
                by =
                    orLast channel.fineVolumeDown param
            in
            setVolume (channel.volume - by) { channel | fineVolumeDown = by }

        0x0C ->
            if param == 0 then
                setVolume 0 channel

            else
                channel

        _ ->
            channel


{-| Puts an envelope at a tick, somewhere on the line between two of its points.
-}
jumpEnvelope : Int -> Maybe Xm.File.Envelope -> Position -> Position
jumpEnvelope tick maybeEnvelope position =
    case maybeEnvelope of
        Just { points } ->
            let
                go : Int -> Position
                go next =
                    case ( FlatArray.get (next - 1) points, FlatArray.get next points ) of
                        ( Just ( fromTime, fromValue ), Just ( toTime, toValue ) ) ->
                            if tick < toTime then
                                let
                                    slope : Int
                                    slope =
                                        256 * (toValue - fromValue) // max 1 (toTime - fromTime)
                                in
                                { tick = tick - 1
                                , point = next
                                , value = 256 * fromValue + slope * (tick - 1 - fromTime)
                                , slope = slope
                                }

                            else
                                go (next + 1)

                        ( Just ( _, lastValue ), Nothing ) ->
                            { tick = tick - 1, point = next - 1, value = 256 * lastValue, slope = 0 }

                        ( Nothing, _ ) ->
                            position
            in
            go 1

        Nothing ->
            position



-- THE TICKS AFTER IT


{-| A later tick of a row, or the first of a row played again (effect EE).
-}
continueRow : Context -> FlatArray Xm.File.Instrument -> Int -> Channel -> ( Channel, Int, Sounding )
continueRow context instruments globalVolume before =
    let
        cell : Xm.File.Cell
        cell =
            before.cell

        ( after, volumeAfter ) =
            volumeInTick cell.volume (cleared before) |> effectInTick context instruments cell globalVolume
    in
    finish context volumeAfter after


cleared : Channel -> Channel
cleared channel =
    case channel.started of
        Just _ ->
            { channel | started = Nothing, quick = False }

        Nothing ->
            if channel.quick then
                { channel | quick = False }

            else
                channel


volumeInTick : Int -> Channel -> Channel
volumeInTick volume channel =
    let
        param : Int
        param =
            modBy 16 volume
    in
    case volume // 16 of
        6 ->
            slideVolume -param channel

        7 ->
            slideVolume param channel

        0x0B ->
            doVibrato { channel | vibrato = setDepth param channel.vibrato }

        0x0D ->
            { channel
                | pan =
                    -- FastTracker 2 goes all the way with a slide of 0
                    if param == 0 then
                        0

                    else
                        max 0 (channel.pan - param)
            }

        0x0E ->
            { channel | pan = min 255 (channel.pan + param) }

        0x0F ->
            slideToTarget channel

        _ ->
            channel


slideVolume : Int -> Channel -> Channel
slideVolume by channel =
    let
        volume : Int
        volume =
            clamp 0 64 (channel.volume + by)
    in
    { channel | volume = volume, heardVolume = volume }


{-| How much a slide's parameter goes up: its high digit, or else down by its low one.
-}
slideBy : Int -> Int
slideBy param =
    if param >= 16 then
        param // 16

    else
        -param


volumeSlide : Int -> Channel -> Channel
volumeSlide newParam channel =
    let
        param : Int
        param =
            orLast channel.volumeSlide newParam
    in
    slideVolume (slideBy param) { channel | volumeSlide = param }


effectInTick : Context -> FlatArray Xm.File.Instrument -> Xm.File.Cell -> Int -> Channel -> ( Channel, Int )
effectInTick context instruments cell globalVolume channel =
    let
        high : Int
        high =
            cell.param // 16

        low : Int
        low =
            modBy 16 cell.param
    in
    case cell.effect of
        0x00 ->
            ( if cell.param == 0 then
                channel

              else
                arpeggio context high low channel
            , globalVolume
            )

        0x01 ->
            let
                by : Int
                by =
                    orLast channel.slideUp cell.param
            in
            ( setPeriod (channel.period - 4 * by) { channel | slideUp = by }, globalVolume )

        0x02 ->
            let
                by : Int
                by =
                    orLast channel.slideDown cell.param
            in
            ( setPeriod (channel.period + 4 * by) { channel | slideDown = by }, globalVolume )

        0x03 ->
            ( slideToTarget channel |> toSemitone context, globalVolume )

        0x04 ->
            ( doVibrato { channel | vibrato = channel.vibrato |> setSpeed high |> setDepth low }, globalVolume )

        0x05 ->
            ( slideToTarget channel |> toSemitone context |> volumeSlide cell.param, globalVolume )

        0x06 ->
            ( doVibrato channel |> volumeSlide cell.param, globalVolume )

        0x07 ->
            ( doTremolo { channel | tremolo = channel.tremolo |> setSpeed high |> setDepth low }, globalVolume )

        0x0A ->
            ( volumeSlide cell.param channel, globalVolume )

        0x0E ->
            ( case high of
                9 ->
                    if low > 0 && modBy low context.tick == 0 then
                        trigger context.linear noEffect instruments 0 channel |> restartInstrument

                    else
                        channel

                0x0C ->
                    if context.tick == low then
                        setVolume 0 channel

                    else
                        channel

                0x0D ->
                    if context.tick == low then
                        delayedNote context instruments cell channel

                    else
                        channel

                _ ->
                    channel
            , globalVolume
            )

        0x11 ->
            let
                param : Int
                param =
                    orLast channel.globalSlide cell.param
            in
            ( { channel | globalSlide = param }, clamp 0 64 (globalVolume + slideBy param) )

        0x14 ->
            ( if context.tick == modBy 32 cell.param then
                releaseKey channel

              else
                channel
            , globalVolume
            )

        0x19 ->
            let
                param : Int
                param =
                    orLast channel.panSlide cell.param
            in
            ( { channel | panSlide = param, pan = clamp 0 255 (channel.pan + slideBy param) }, globalVolume )

        0x1B ->
            ( retrig context instruments channel, globalVolume )

        0x1D ->
            ( tremor (orLast channel.tremor cell.param) channel, globalVolume )

        _ ->
            ( channel, globalVolume )


noEffect : Xm.File.Cell
noEffect =
    { note = 0, instrument = 0, volume = 0, effect = 0, param = 0 }


delayedNote : Context -> FlatArray Xm.File.Instrument -> Xm.File.Cell -> Channel -> Channel
delayedNote context instruments cell channel =
    let
        started : Channel
        started =
            trigger context.linear noEffect instruments cell.note channel

        withVolume : Channel
        withVolume =
            restartInstrument
                (if cell.instrument > 0 then
                    resetVolume started

                 else
                    started
                )
    in
    -- "Key off" is taken back by what restarts the instrument, as in FastTracker 2.
    if cell.volume >= 0x10 && cell.volume <= 0x5F || cell.volume // 16 == 0x0C then
        volumeAtStart cell.volume withVolume

    else
        withVolume


{-| Plays the chord's notes in turn. FastTracker 2 counts the ticks down, so the order depends on the
speed, and from 16 ticks on it reads past the end of its table.
-}
arpeggio : Context -> Int -> Int -> Channel -> Channel
arpeggio context first second channel =
    let
        left : Int
        left =
            context.speed - context.tick

        semitones : Int
        semitones =
            if left > 16 then
                second

            else if left == 16 then
                0

            else
                case modBy 3 left of
                    0 ->
                        0

                    1 ->
                        first

                    _ ->
                        second
    in
    { channel
        | heardPeriod =
            if semitones == 0 then
                channel.period

            else
                semitonesAbove context.linear channel semitones
    }


slideToTarget : Channel -> Channel
slideToTarget channel =
    if channel.slideTarget == 0 || channel.period == channel.slideTarget then
        channel

    else if channel.period > channel.slideTarget then
        setPeriod (max channel.slideTarget (channel.period - channel.slideSpeed)) channel

    else
        setPeriod (min channel.slideTarget (channel.period + channel.slideSpeed)) channel


toSemitone : Context -> Channel -> Channel
toSemitone context channel =
    if channel.bySemitones then
        { channel | heardPeriod = semitonesAbove context.linear channel 0 }

    else
        channel


{-| A wave's height at its position, from 0 to 255: in its second half, it goes the other way.
-}
waveHeight : Bool -> Wave -> Int
waveHeight secondHalf wave =
    let
        step : Int
        step =
            modBy 32 (wave.position // 4)
    in
    case Bitwise.and 3 wave.form of
        0 ->
            floor (255.5 * sin (pi * toFloat step / 32))

        1 ->
            if secondHalf then
                255 - 8 * step

            else
                8 * step

        _ ->
            255


advance : Wave -> Wave
advance wave =
    { wave | position = Bitwise.and 255 (wave.position + wave.speed) }


doVibrato : Channel -> Channel
doVibrato channel =
    let
        by : Int
        by =
            waveHeight (channel.vibrato.position >= 128) channel.vibrato * channel.vibrato.depth // 32
    in
    { channel
        | heardPeriod =
            if channel.vibrato.position >= 128 then
                channel.period - by

            else
                channel.period + by
        , vibrato = advance channel.vibrato
    }


doTremolo : Channel -> Channel
doTremolo channel =
    let
        by : Int
        by =
            -- FastTracker 2 looks at the wrong wave's half here
            waveHeight (channel.vibrato.position >= 128) channel.tremolo * channel.tremolo.depth // 64
    in
    { channel
        | heardVolume =
            clamp 0
                64
                (if channel.tremolo.position >= 128 then
                    channel.volume - by

                 else
                    channel.volume + by
                )
        , tremolo = advance channel.tremolo
    }


{-| Turns the sound on and off, for a number of ticks each.
-}
tremor : Int -> Channel -> Channel
tremor param channel =
    let
        on : Bool
        on =
            if channel.tremorLeft > 0 then
                channel.tremorOn

            else
                not channel.tremorOn
    in
    { channel
        | tremor = param
        , tremorOn = on
        , tremorLeft =
            if channel.tremorLeft > 0 then
                channel.tremorLeft - 1

            else if on then
                param // 16

            else
                modBy 16 param
        , heardVolume =
            if on then
                channel.volume

            else
                0
        , quick = True
    }


{-| Starts the note again every few ticks, louder or softer each time (effect R).
-}
retrig : Context -> FlatArray Xm.File.Instrument -> Channel -> Channel
retrig context instruments channel =
    if channel.retrigCount + 1 < channel.retrigSpeed then
        { channel | retrigCount = channel.retrigCount + 1 }

    else
        let
            old : Int
            old =
                channel.volume

            volume : Int
            volume =
                case channel.retrigVolume of
                    1 ->
                        old - 1

                    2 ->
                        old - 2

                    3 ->
                        old - 4

                    4 ->
                        old - 8

                    5 ->
                        old - 16

                    6 ->
                        old // 2 + old // 8 + old // 16

                    7 ->
                        old // 2

                    9 ->
                        old + 1

                    0x0A ->
                        old + 2

                    0x0B ->
                        old + 4

                    0x0C ->
                        old + 8

                    0x0D ->
                        old + 16

                    0x0E ->
                        old + old // 2

                    0x0F ->
                        2 * old

                    _ ->
                        old

            louder : Channel
            louder =
                setVolume volume { channel | retrigCount = 0 }

            column : Int
            column =
                channel.cell.volume
        in
        trigger context.linear
            noEffect
            instruments
            0
            (if column >= 0x10 && column <= 0x5F || column // 16 == 0x0C then
                volumeAtStart column louder

             else
                louder
            )



-- WHAT IS HEARD


{-| The end of every tick: the envelopes, the fade-out and the instrument's own vibrato move on, and
with them comes how the channel sounds until the next one.
-}
finish : Context -> Int -> Channel -> ( Channel, Int, Sounding )
finish context globalVolume channel =
    let
        instrument : Xm.File.Instrument
        instrument =
            channel.instrument

        fade : Int
        fade =
            if channel.keyOff then
                max 0 (channel.fade - channel.fadeSpeed)

            else
                channel.fade

        volumeEnvelope : Position
        volumeEnvelope =
            stepEnvelope channel.keyOff instrument.volumeEnvelope channel.volumeEnvelope

        panEnvelope : Position
        panEnvelope =
            stepEnvelope channel.keyOff instrument.panEnvelope channel.panEnvelope

        ( amount, sweep ) =
            if channel.vibratoSweep > 0 && not channel.keyOff then
                if (channel.vibratoAmount + channel.vibratoSweep) // 256 > instrument.vibratoDepth then
                    ( 256 * instrument.vibratoDepth, 0 )

                else
                    ( channel.vibratoAmount + channel.vibratoSweep, channel.vibratoSweep )

            else
                ( channel.vibratoAmount, channel.vibratoSweep )

        vibratoPosition : Int
        vibratoPosition =
            Bitwise.and 255 (channel.vibratoPosition + instrument.vibratoRate)

        period : Int
        period =
            if instrument.vibratoDepth > 0 then
                channel.heardPeriod + autoVibrato instrument.vibratoType vibratoPosition * amount // 16384

            else
                channel.heardPeriod
    in
    ( if
        channel.keyOff
            || instrument.volumeEnvelope
            /= Nothing
            || instrument.panEnvelope
            /= Nothing
            || instrument.vibratoDepth
            > 0
      then
        { channel
            | fade = fade
            , volumeEnvelope = volumeEnvelope
            , panEnvelope = panEnvelope
            , vibratoPosition = vibratoPosition
            , vibratoAmount = amount
            , vibratoSweep = sweep
        }

      else
        channel
    , globalVolume
    , { frequency = frequencyOf context.linear period
      , volume =
            toFloat (globalVolume * channel.heardVolume)
                / 4096
                * (toFloat fade / toFloat fullFade)
                * (case instrument.volumeEnvelope of
                    Just _ ->
                        toFloat (clamp 0 16384 volumeEnvelope.value) / 16384

                    Nothing ->
                        1
                  )
      , pan =
            case instrument.panEnvelope of
                Just _ ->
                    -- The nearer to a side it is, the less far the envelope moves it.
                    clamp
                        0
                        255
                        (channel.pan
                            + (clamp 0 16384 panEnvelope.value - 8192)
                            * (128 - abs (channel.pan - 128))
                            // 8192
                        )

                Nothing ->
                    channel.pan
      }
    )


{-| An instrument's vibrato at a position from 0 to 255, from -64 to 64.
-}
autoVibrato : Int -> Int -> Int
autoVibrato form position =
    case form of
        1 ->
            if position > 127 then
                64

            else
                -64

        2 ->
            Bitwise.and 127 (position // 2 + 64) - 64

        3 ->
            Bitwise.and 127 (64 - position // 2) - 64

        _ ->
            round (-64 * sin (2 * pi * toFloat position / 256))


stepEnvelope : Bool -> Maybe Xm.File.Envelope -> Position -> Position
stepEnvelope keyOff maybeEnvelope position =
    case maybeEnvelope of
        Nothing ->
            position

        Just envelope ->
            let
                tick : Int
                tick =
                    position.tick + 1
            in
            case FlatArray.get position.point envelope.points of
                Just ( time, value ) ->
                    if tick == time then
                        reachPoint keyOff envelope tick position.point value

                    else
                        { position | tick = tick, value = clamp 0 16384 (position.value + position.slope) }

                Nothing ->
                    position


{-| At a point: from here to the next one, unless it stays here or is at the loop's end.
-}
reachPoint : Bool -> Xm.File.Envelope -> Int -> Int -> Int -> Position
reachPoint keyOff envelope tick point value =
    let
        from : { tick : Int, point : Int, value : Int }
        from =
            case envelope.loop of
                Just ( start, end ) ->
                    if point == end && not (keyOff && envelope.sustain == Just point) then
                        case FlatArray.get start envelope.points of
                            Just ( startTime, startValue ) ->
                                { tick = startTime, point = start, value = startValue }

                            Nothing ->
                                { tick = tick, point = point, value = value }

                    else
                        { tick = tick, point = point, value = value }

                Nothing ->
                    { tick = tick, point = point, value = value }

        stay : Position
        stay =
            { tick = from.tick, point = from.point, value = 256 * from.value, slope = 0 }
    in
    if envelope.sustain == Just from.point && not keyOff then
        stay

    else
        case FlatArray.get (from.point + 1) envelope.points of
            Just ( nextTime, nextValue ) ->
                { stay
                    | point = from.point + 1
                    , slope =
                        if nextTime > from.tick then
                            256 * (nextValue - from.value) // (nextTime - from.tick)

                        else
                            0
                }

            Nothing ->
                stay
