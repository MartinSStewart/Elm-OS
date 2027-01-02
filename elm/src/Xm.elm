module Xm exposing
    ( isXm, Info, info, title, sampleRate, samplesPerBlock
    , Decoder, startAt, next
    )

{-| Plays XM songs, FastTracker 2's: not recorded sound, but short samples of instruments and the notes
to play them with, up to 32 at once. The sound is worked out here a tick (some 20 ms) at a time, as the
song is played.

Xm/File.elm reads the file, Xm/Timeline.elm finds the order its rows are played in and
Xm/Channel.elm what each channel does in a tick; this mixes what they come to.

A song is played once, up to where it would start to repeat itself.

@docs isXm, Info, info, title, sampleRate, samplesPerBlock
@docs Decoder, startAt, next

-}

import Bytes exposing (Bytes)
import Dict exposing (Dict)
import FlatArray exposing (FlatArray)
import LargeData exposing (LargeData)
import Xm.Channel
import Xm.File
import Xm.Timeline


isXm : LargeData Bytes -> Bool
isXm =
    Xm.File.isXm


{-| How many samples (of each of its two channels) a song is.
-}
type alias Info =
    { samples : Int }


sampleRate : Int
sampleRate =
    48000


{-| Of each channel.
-}
samplesPerBlock : Int
samplesPerBlock =
    1024


info : LargeData Bytes -> Result String Info
info bytes =
    Xm.File.read bytes
        |> Result.andThen
            (\song ->
                let
                    length : Int
                    length =
                        Xm.Timeline.timeline song |> List.map stepSamples |> List.sum
                in
                if length == 0 then
                    Err "it has no notes"

                else
                    Ok { samples = length }
            )


{-| What the file says the song is called. Some have something else there, or nothing.
-}
title : LargeData Bytes -> String
title bytes =
    Xm.File.title bytes


stepSamples : Xm.Timeline.Step -> Int
stepSamples step =
    step.speed * step.times * Xm.Timeline.tickSamples sampleRate step.bpm



-- PLAYING


type Decoder
    = Decoder
        { bytes : LargeData Bytes
        , song : Xm.File.Song
        , player : Player
        , -- The data of the samples used so far, by where they are in the file
          data : Dict Int (FlatArray Float)
        , -- What is worked out of the next block already
          ready : FlatArray Float
        }


{-| Where the song is: the row (the first of `steps`) and the tick in it, which is played next.
-}
type alias Player =
    { steps : List Xm.Timeline.Step
    , tick : Int
    , volume : Int
    , channels : List Channel
    }


type alias Channel =
    { state : Xm.Channel.Channel, voice : Maybe Voice }


{-| A sample being played, how far it is in it, and how loud it is left and right.
-}
type alias Voice =
    { sample : Xm.File.Sample, position : Float, left : Float, right : Float }


{-| A voice for the length of a tick. `step` is how far it goes in its sample each time; its volume
goes from the voice's to `left` and `right` in the first `ramp` samples, and stays there.
-}
type alias Part =
    { voice : Voice, step : Float, left : Float, right : Float, ramp : Int }


{-| A decoder whose next block is this one. The song is gone through from the start up to there,
without mixing it.
-}
startAt : LargeData Bytes -> Int -> Decoder
startAt bytes block =
    case Xm.File.read bytes of
        Ok song ->
            { steps = Xm.Timeline.timeline song
            , tick = 0
            , volume = 64
            , channels = List.repeat song.channels { state = Xm.Channel.init, voice = Nothing }
            }
                |> goTo bytes song (block * samplesPerBlock)

        Err _ ->
            Decoder
                { bytes = bytes
                , song = Xm.File.noSong
                , player = { steps = [], tick = 0, volume = 0, channels = [] }
                , data = Dict.empty
                , ready = FlatArray.empty
                }


goTo : LargeData Bytes -> Xm.File.Song -> Int -> Player -> Decoder
goTo bytes song samples player =
    case playTick song player of
        Just tick ->
            if samples > 0 && samples >= tick.length then
                goTo bytes song (samples - max 1 tick.length) tick.after

            else
                let
                    data : Dict Int (FlatArray Float)
                    data =
                        withData bytes tick.parts Dict.empty
                in
                Decoder
                    { bytes = bytes
                    , song = song
                    , player = tick.after
                    , data = data
                    , ready = FlatArray.slice (2 * samples) (2 * tick.length) (mix data tick.length tick.parts)
                    }

        Nothing ->
            Decoder { bytes = bytes, song = song, player = player, data = Dict.empty, ready = FlatArray.empty }


{-| The next block's samples (from -1 to 1, left and right in turn), and the decoder after it.
Nothing when the song is over.
-}
next : Decoder -> Maybe ( FlatArray Float, Decoder )
next decoder =
    nextHelper maxTicks decoder


{-| The most ticks in a block: one is some hundreds of samples.
-}
maxTicks : Int
maxTicks =
    1000


nextHelper : Int -> Decoder -> Maybe ( FlatArray Float, Decoder )
nextHelper stepsLeft (Decoder decoder) =
    if stepsLeft <= 0 then
        Nothing

    else if FlatArray.length decoder.ready >= 2 * samplesPerBlock then
        Just
            ( FlatArray.slice 0 (2 * samplesPerBlock) decoder.ready
            , Decoder
                { decoder
                    | ready = FlatArray.slice (2 * samplesPerBlock) (FlatArray.length decoder.ready) decoder.ready
                }
            )

    else
        case playTick decoder.song decoder.player of
            Just tick ->
                let
                    data : Dict Int (FlatArray Float)
                    data =
                        withData decoder.bytes tick.parts decoder.data

                    mixed : FlatArray Float
                    mixed =
                        mix data tick.length tick.parts
                in
                nextHelper (stepsLeft - 1)
                    (Decoder
                        { decoder
                            | player = tick.after
                            , data = data
                            , ready =
                                FlatArray.append decoder.ready
                                    (if List.isEmpty tick.after.steps then
                                        fadeOut mixed

                                     else
                                        mixed
                                    )
                        }
                    )

            Nothing ->
                if FlatArray.isEmpty decoder.ready then
                    Nothing

                else
                    Just ( decoder.ready, Decoder { decoder | ready = FlatArray.empty } )


{-| The song's last tick, in which the notes still playing go silent, so that there is no click.
-}
fadeOut : FlatArray Float -> FlatArray Float
fadeOut samples =
    let
        count : Int
        count =
            FlatArray.length samples
    in
    FlatArray.indexedMap (\i sample -> sample * toFloat (count - i) / toFloat count) samples


{-| The song's next tick: how many samples it is, and what sounds in it.
-}
playTick : Xm.File.Song -> Player -> Maybe { length : Int, parts : List Part, after : Player }
playTick song player =
    case player.steps of
        step :: rest ->
            let
                length : Int
                length =
                    Xm.Timeline.tickSamples sampleRate step.bpm

                context : Xm.Channel.Context
                context =
                    { linear = song.linear, speed = step.speed, tick = modBy step.speed player.tick }

                played : Played
                played =
                    if player.tick == 0 then
                        List.map2 Tuple.pair (rowCells song step) player.channels
                            |> List.foldl
                                (\( cell, channel ) before ->
                                    Xm.Channel.startRow context song.instruments cell before.volume channel.state
                                        |> playChannel length channel.voice before
                                )
                                { volume = player.volume, channels = [], parts = [] }

                    else
                        List.foldl
                            (\channel before ->
                                Xm.Channel.continueRow context song.instruments before.volume channel.state
                                    |> playChannel length channel.voice before
                            )
                            { volume = player.volume, channels = [], parts = [] }
                            player.channels

                isLast : Bool
                isLast =
                    player.tick + 1 >= step.speed * step.times
            in
            Just
                { length = length
                , parts = played.parts
                , after =
                    { steps =
                        if isLast then
                            rest

                        else
                            player.steps
                    , tick =
                        if isLast then
                            0

                        else
                            player.tick + 1
                    , volume = played.volume
                    , channels = List.reverse played.channels
                    }
                }

        [] ->
            Nothing


rowCells : Xm.File.Song -> Xm.Timeline.Step -> List Xm.File.Cell
rowCells song step =
    case FlatArray.get step.pattern song.patterns of
        Just pattern ->
            List.range (step.row * song.channels) ((step.row + 1) * song.channels - 1)
                |> List.map (\i -> FlatArray.get i pattern.cells |> Maybe.withDefault Xm.File.noCell)

        Nothing ->
            List.repeat song.channels Xm.File.noCell


{-| The channels done so far in a tick, the last first.
-}
type alias Played =
    { volume : Int, channels : List Channel, parts : List Part }


playChannel : Int -> Maybe Voice -> Played -> ( Xm.Channel.Channel, Int, Xm.Channel.Sounding ) -> Played
playChannel length before played ( state, volume, sounding ) =
    let
        current : Maybe Voice
        current =
            case state.started of
                Just offset ->
                    if offset < state.sample.length then
                        Just { sample = state.sample, position = toFloat offset, left = 0, right = 0 }

                    else
                        Nothing

                Nothing ->
                    before

        -- A note that another one takes the place of doesn't stop at once, as that would click.
        ending : List Part
        ending =
            case ( state.started, before ) of
                ( Just _, Just voice ) ->
                    if voice.left > 0 || voice.right > 0 then
                        [ { voice = voice, step = stepOf sounding, left = 0, right = 0, ramp = shortRamp } ]

                    else
                        []

                ( Just _, Nothing ) ->
                    []

                ( Nothing, _ ) ->
                    []
    in
    case current of
        Just voice ->
            let
                step : Float
                step =
                    stepOf sounding

                left : Float
                left =
                    loudness * sounding.volume * sqrt (toFloat (256 - sounding.pan) / 256)

                right : Float
                right =
                    loudness * sounding.volume * sqrt (toFloat sounding.pan / 256)
            in
            { volume = volume
            , channels =
                { state = state
                , voice =
                    voiceAt (voice.position + toFloat length * step) voice.sample
                        |> Maybe.map
                            (\position -> { sample = voice.sample, position = position, left = left, right = right })
                }
                    :: played.channels
            , parts =
                (if voice.left > 0 || voice.right > 0 || left > 0 || right > 0 then
                    { voice = voice
                    , step = step
                    , left = left
                    , right = right
                    , ramp =
                        if state.quick then
                            shortRamp

                        else
                            length
                    }
                        :: ending

                 else
                    ending
                )
                    ++ played.parts
            }

        Nothing ->
            { volume = volume
            , channels = { state = state, voice = Nothing } :: played.channels
            , parts = ending ++ played.parts
            }


stepOf : Xm.Channel.Sounding -> Float
stepOf sounding =
    sounding.frequency / toFloat sampleRate


{-| How loud a voice at its loudest is. A song's voices together can go over 1, where they are cut
off, but not many do with this.
-}
loudness : Float
loudness =
    0.3


{-| How many samples a volume takes to change when it isn't a slide: 5 ms, as in FastTracker 2.
-}
shortRamp : Int
shortRamp =
    240


{-| The same position in a sample's first time through its loop; Nothing after the end of one that
doesn't loop.
-}
voiceAt : Float -> Xm.File.Sample -> Maybe Float
voiceAt position sample =
    if sample.loopLength > 0 then
        Just (inLoop (toFloat sample.loopStart) (loopSpan sample) position)

    else if position < toFloat sample.length then
        Just position

    else
        Nothing


inLoop : Float -> Float -> Float -> Float
inLoop start span position =
    if position < start + span then
        position

    else
        position - span * toFloat (floor ((position - start) / span))


{-| How far a loop goes until it is back where it was.
-}
loopSpan : Xm.File.Sample -> Float
loopSpan sample =
    toFloat
        (if sample.pingPong then
            2 * sample.loopLength

         else
            sample.loopLength
        )



-- MIXING


{-| Reads the samples these play that weren't used before.
-}
withData : LargeData Bytes -> List Part -> Dict Int (FlatArray Float) -> Dict Int (FlatArray Float)
withData bytes parts data =
    List.foldl
        (\{ voice } done ->
            if Dict.member voice.sample.at done then
                done

            else
                Dict.insert voice.sample.at (unrolled voice.sample (Xm.File.samples bytes voice.sample)) done
        )
        data
        parts


{-| A sample with what `mixPart` reads around it: a 0 before it, the way back of a loop that goes back
and forth, and 3 more after the end.
-}
unrolled : Xm.File.Sample -> FlatArray Float -> FlatArray Float
unrolled sample samples =
    let
        end : Int
        end =
            if sample.loopLength > 0 && sample.pingPong then
                sample.length + sample.loopLength

            else
                sample.length

        at : Int -> Int -> Float
        at stepsLeft i =
            if stepsLeft <= 0 then
                0

            else if i < 0 then
                0

            else if i < sample.length then
                FlatArray.get i samples |> Maybe.withDefault 0

            else if i < end then
                FlatArray.get (2 * sample.length - 1 - i) samples |> Maybe.withDefault 0

            else if sample.loopLength > 0 then
                at (stepsLeft - 1) (i - end + sample.loopStart)

            else
                0
    in
    FlatArray.initialize (end + 4) (\i -> at 5 (i - 1))


{-| Left and right in turn.
-}
mix : Dict Int (FlatArray Float) -> Int -> List Part -> FlatArray Float
mix data length parts =
    List.foldl
        (\part mixed ->
            case Dict.get part.voice.sample.at data of
                Just samples ->
                    mixPart samples length part mixed

                Nothing ->
                    mixed
        )
        (FlatArray.repeat (2 * length) 0)
        parts


mixPart : FlatArray Float -> Int -> Part -> FlatArray Float -> FlatArray Float
mixPart samples length part mixed =
    let
        voice : Voice
        voice =
            part.voice

        loopStart : Float
        loopStart =
            toFloat voice.sample.loopStart

        span : Float
        span =
            loopSpan voice.sample

        at : Int -> Float
        at i =
            case FlatArray.get i samples of
                Just sample ->
                    sample

                Nothing ->
                    0

        -- The sample between its points: a cubic through the four around it.
        sound : FlatArray Float
        sound =
            FlatArray.initialize length
                (\i ->
                    let
                        straight : Float
                        straight =
                            voice.position + toFloat i * part.step

                        position : Float
                        position =
                            if span > 0 then
                                inLoop loopStart span straight

                            else
                                straight

                        index : Int
                        index =
                            floor position

                        between : Float
                        between =
                            position - toFloat index

                        a : Float
                        a =
                            at index

                        b : Float
                        b =
                            at (index + 1)

                        c : Float
                        c =
                            at (index + 2)

                        d : Float
                        d =
                            at (index + 3)
                    in
                    b
                        + 0.5
                        * between
                        * (c - a + between * (2 * a - 5 * b + 4 * c - d + between * (3 * (b - c) + d - a)))
                )

        gain : Float -> Float -> Int -> Float
        gain from to i =
            if i >= part.ramp then
                to

            else
                from + (to - from) * toFloat i / toFloat part.ramp
    in
    FlatArray.indexedMap
        (\j sofar ->
            let
                i : Int
                i =
                    j // 2
            in
            case FlatArray.get i sound of
                Just value ->
                    if modBy 2 j == 0 then
                        sofar + value * gain voice.left part.left i

                    else
                        sofar + value * gain voice.right part.right i

                Nothing ->
                    sofar
        )
        mixed
