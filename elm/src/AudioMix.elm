module AudioMix exposing
    ( Mixer, init, setGraph, mix, playsAfter
    , encodeGraph, decodeGraph, encodeSource, decodeSource
    )

{-| The audio process (host/init/src/audio.rs): this same build, started again, which
keeps the latest description of what should be playing (Audio.elm's voices, and their
sources) and works out the samples, a few milliseconds at a time, when the host asks
for them. The host writes them to the sound card.

It is a process of its own so that a slow frame (or a garbage collection) in the
program doesn't keep the host waiting for samples, which would be heard as a gap. Its
heap is small, so its own pauses are short.

@docs Mixer, init, setGraph, mix, playsAfter
@docs encodeGraph, decodeGraph, encodeSource, decodeSource

-}

import Audio
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import FlatArray exposing (FlatArray)
import Postcard
import Set exposing (Set)


{-| The voices playing, and the sources they play, by id.
-}
type alias Mixer =
    { sources : Dict Int Audio.SourceData, voices : List Audio.Voice }


init : Mixer
init =
    { sources = Dict.empty, voices = [] }


{-| A new description: the voices, and the sources they play that weren't in the last
one (Persist.elm sends each source once while the voices play it). Sources no voice
plays any more are dropped.
-}
setGraph : List Audio.Voice -> List Audio.SourceData -> Mixer -> Mixer
setGraph voices newSources mixer =
    let
        used : Set Int
        used =
            Set.fromList (List.map .source voices)

        sources : Dict Int Audio.SourceData
        sources =
            List.foldl (\source -> Dict.insert source.id source) mixer.sources newSources
    in
    { sources = Dict.filter (\id _ -> Set.member id used) sources, voices = voices }


{-| The samples for `frames` frames at `sampleRate`, the first heard at `startMs` (wall
clock, as `Time.posixToMillis`, but with a fraction): 16-bit little-endian, left and
right.
-}
mix : { startMs : Float, frames : Int, sampleRate : Int } -> Mixer -> Bytes
mix request mixer =
    let
        playing : List (List ( Float, Float ))
        playing =
            List.filterMap
                (\voice ->
                    Dict.get voice.source mixer.sources
                        |> Maybe.andThen
                            (\source ->
                                if playsDuring request voice source then
                                    voiceSamples request voice source

                                else
                                    Nothing
                            )
                )
                mixer.voices
    in
    case playing of
        [] ->
            Bytes.Encode.encode (Bytes.Encode.sequence (List.repeat (2 * request.frames) (Bytes.Encode.signedInt16 Bytes.LE 0)))

        first :: rest ->
            Bytes.Encode.encode
                (Bytes.Encode.sequence
                    (List.map
                        (\( l, r ) -> Bytes.Encode.sequence [ Bytes.Encode.signedInt16 Bytes.LE (toSample l), Bytes.Encode.signedInt16 Bytes.LE (toSample r) ])
                        (List.foldl (List.map2 (\( leftA, rightA ) ( leftB, rightB ) -> ( leftA + leftB, rightA + rightB ))) first rest)
                    )
                )


{-| Whether any voice plays at or after wall-clock time `t` (ms): one that loops, or
hasn't got to its source's end. When none does, the host can stop the sound card.
-}
playsAfter : Float -> Mixer -> Bool
playsAfter t mixer =
    List.any
        (\voice ->
            case Dict.get voice.source mixer.sources of
                Just source ->
                    let
                        lengthMs : Float
                        lengthMs =
                            toFloat (Bytes.width source.samples // (2 * max 1 source.channels)) * 1000 / toFloat (max 1 source.sampleRate)
                    in
                    case voice.loop of
                        Just _ ->
                            True

                        Nothing ->
                            -- Not at its end yet, and not stopped for good (a rate of 0
                            -- from its last point on).
                            sourceMs voice t
                                < lengthMs
                                && (List.any (List.any (\( time, _ ) -> time > t)) voice.rateAt
                                        || List.all (\line -> volumeAt t line > 0) voice.rateAt
                                   )

                Nothing ->
                    False
        )
        mixer.voices


{-| Whether a voice that doesn't loop could be heard during the request, cheaply, so
that a song's notes that have finished or not started yet cost next to nothing.
-}
playsDuring : { startMs : Float, frames : Int, sampleRate : Int } -> Audio.Voice -> Audio.SourceData -> Bool
playsDuring request voice source =
    case voice.loop of
        Just _ ->
            True

        Nothing ->
            let
                lengthMs : Float
                lengthMs =
                    toFloat (Bytes.width source.samples // (2 * max 1 source.channels)) * 1000 / toFloat (max 1 source.sampleRate)

                endMs : Float
                endMs =
                    request.startMs + toFloat request.frames * 1000 / toFloat (max 1 request.sampleRate)
            in
            endMs > voice.startTime && sourceMs voice endMs > 0 && sourceMs voice (max voice.startTime request.startMs) < lengthMs


{-| Where in the source (ms, before looping) a voice is at wall-clock time t: its
`startAt` and all its playback rates have played since it started.
-}
sourceMs : Audio.Voice -> Float -> Float
sourceMs voice t =
    voice.startAt + played voice voice.startTime t


{-| How much of the source the rates play from wall-clock time a to b (b - a at rate 1).
Exact for up to three nested rate lines: each piece between their
points is a polynomial of degree at most 3, which Simpson's rule gets exactly.
-}
played : Audio.Voice -> Float -> Float -> Float
played voice a b =
    if b <= a then
        0

    else
        case voice.rateAt of
            [] ->
                b - a

            _ ->
                let
                    cuts : List Float
                    cuts =
                        a
                            :: (List.concatMap (List.map Tuple.first) voice.rateAt |> List.filter (\time -> time > a && time < b) |> List.sort)
                            ++ [ b ]
                in
                List.map2
                    (\from to ->
                        -- A rate can jump at a point, so the piece's ends take the rate on
                        -- its side of the point. (Stepping just inside instead doesn't work:
                        -- wall-clock times are about 1.8e12 ms, where a double's steps are
                        -- 0.0002 ms, so a small step lands back on the point.)
                        (to - from) / 6 * (rateAfter voice from + 4 * rateAt voice ((from + to) / 2) + rateAt voice to)
                    )
                    cuts
                    (List.drop 1 cuts)
                    |> List.sum


{-| The playback rate at wall-clock time t: where a rate jumps at t, the rate up to t.
-}
rateAt : Audio.Voice -> Float -> Float
rateAt voice t =
    List.foldl (\line rate -> rate * volumeAt t line) 1 voice.rateAt


{-| The playback rate just after wall-clock time t: where a rate jumps at t, the rate it
jumps to.
-}
rateAfter : Audio.Voice -> Float -> Float
rateAfter voice t =
    List.foldl (\line rate -> rate * valueAfter t line) 1 voice.rateAt


{-| The value a timeline (sorted by time) has just after time t, as `volumeAt` gives
it just before.
-}
valueAfter : Float -> List ( Float, Float ) -> Float
valueAfter time timeline =
    case timeline of
        [] ->
            1

        ( fromTime, fromValue ) :: rest ->
            if time < fromTime then
                fromValue

            else
                case rest of
                    [] ->
                        fromValue

                    ( toTime, toValue ) :: _ ->
                        if time >= toTime then
                            valueAfter time rest

                        else
                            fromValue + (toValue - fromValue) * (time - fromTime) / (toTime - fromTime)


toSample : Float -> Int
toSample x =
    round (32767 * clamp -1 1 x)


{-| One voice's left and right samples, or Nothing when it is silent all through.
-}
voiceSamples : { startMs : Float, frames : Int, sampleRate : Int } -> Audio.Voice -> Audio.SourceData -> Maybe (List ( Float, Float ))
voiceSamples request voice source =
    let
        msPerFrame : Float
        msPerFrame =
            1000 / toFloat request.sampleRate

        channels : Int
        channels =
            max 1 source.channels

        frameCount : Int
        frameCount =
            Bytes.width source.samples // (2 * channels)

        lengthMs : Float
        lengthMs =
            toFloat frameCount * 1000 / toFloat (max 1 source.sampleRate)

        endMs : Float
        endMs =
            request.startMs + toFloat request.frames * msPerFrame

        loop : Maybe { loopStart : Float, loopEnd : Float }
        loop =
            voice.loop
                |> Maybe.map (\l -> { loopStart = max 0 l.loopStart, loopEnd = min lengthMs l.loopEnd })
                |> Maybe.andThen
                    (\l ->
                        if l.loopEnd > l.loopStart then
                            Just l

                        else
                            Nothing
                    )

        -- Wall-clock time of frame i.
        frameTime : Int -> Float
        frameTime i =
            request.startMs + toFloat i * msPerFrame

        -- Where in the source (ms, before looping) each frame is: worked out exactly for
        -- the first, then a frame at a time.
        unlooped : List Float
        unlooped =
            case voice.rateAt of
                [] ->
                    List.map (\i -> voice.startAt + frameTime i - voice.startTime) (List.range 0 (request.frames - 1))

                _ ->
                    let
                        -- Where a rate line has a point (a corner, or a jump) in this request.
                        corners : List Float
                        corners =
                            List.concatMap (List.map Tuple.first) voice.rateAt
                                |> List.filter (\time -> time >= request.startMs && time <= frameTime request.frames)

                        first : Float
                        first =
                            sourceMs voice request.startMs
                    in
                    List.range 1 (request.frames - 1)
                        |> List.foldl
                            (\i ( ( last, lastRate ), acc ) ->
                                let
                                    from =
                                        max voice.startTime (frameTime (i - 1))

                                    to =
                                        max voice.startTime (frameTime i)

                                    rate =
                                        rateAt voice to

                                    p =
                                        if List.any (\corner -> corner >= from && corner <= to) corners then
                                            -- Exactly, across the corner.
                                            last + played voice from to

                                        else
                                            -- The rate is a straight line (or close to one, for
                                            -- nested lines) between frames.
                                            last + (to - from) * (lastRate + rate) / 2
                                in
                                ( ( p, rate ), p :: acc )
                            )
                            ( ( first, rateAfter voice (max voice.startTime request.startMs) ), [ first ] )
                        |> Tuple.second
                        |> List.reverse

        -- Where in the source (ms) the sound is at wall-clock time t, if it is playing.
        position : Float -> Float -> Maybe Float
        position t p =
            if t < voice.startTime then
                Nothing

            else
                case loop of
                    Just l ->
                        if p >= l.loopEnd then
                            Just (l.loopStart + fmod (p - l.loopStart) (l.loopEnd - l.loopStart))

                        else if p < 0 then
                            Nothing

                        else
                            Just p

                    Nothing ->
                        if p < 0 || p >= lengthMs then
                            Nothing

                        else
                            Just p

        -- Frames into the source, with a fraction.
        frames : List (Maybe Float)
        frames =
            List.map2
                (\i p -> position (frameTime i) p |> Maybe.map (\at -> at * toFloat source.sampleRate / 1000))
                (List.range 0 (request.frames - 1))
                unlooped

        indexes : List Int
        indexes =
            List.filterMap (Maybe.map floor) frames
    in
    if endMs <= voice.startTime || frameCount == 0 then
        Nothing

    else
        case ( List.minimum indexes, List.maximum indexes ) of
            ( Just lo, Just hi ) ->
                let
                    from : Int
                    from =
                        clamp 0 (frameCount - 1) lo

                    to : Int
                    to =
                        clamp 0 (frameCount - 1) (hi + 1)

                    -- The source's samples from frame `from` to `to`, interleaved.
                    window : FlatArray Int
                    window =
                        readFrames source.samples channels from (to - from + 1)

                    sample : Int -> Int -> Float
                    sample channel frame =
                        FlatArray.get ((clamp from to frame - from) * channels + channel) window |> Maybe.withDefault 0 |> toFloat

                    gainAt : Float -> Float
                    gainAt t =
                        List.foldl (\timeline g -> g * volumeAt t timeline) voice.volume voice.volumeAt
                in
                Just
                    (List.indexedMap
                        (\i maybeFrame ->
                            case maybeFrame of
                                Just f ->
                                    let
                                        i0 =
                                            floor f

                                        frac =
                                            f - toFloat i0

                                        at channel =
                                            sample channel i0 * (1 - frac) + sample channel (i0 + 1) * frac

                                        gain =
                                            gainAt (request.startMs + toFloat i * msPerFrame) / 32768
                                    in
                                    if channels == 1 then
                                        let
                                            s =
                                                at 0 * gain
                                        in
                                        ( s, s )

                                    else
                                        ( at 0 * gain, at 1 * gain )

                                Nothing ->
                                    ( 0, 0 )
                        )
                        frames
                    )

            _ ->
                Nothing


fmod : Float -> Float -> Float
fmod x m =
    x - m * toFloat (floor (x / m))


{-| The volume a `scaleVolumeAt` timeline (sorted by time) gives at time t.
-}
volumeAt : Float -> List ( Float, Float ) -> Float
volumeAt time timeline =
    case timeline of
        [] ->
            1

        ( fromTime, fromVolume ) :: rest ->
            if time <= fromTime then
                fromVolume

            else
                case rest of
                    [] ->
                        fromVolume

                    ( toTime, toVolume ) :: _ ->
                        if time >= toTime then
                            volumeAt time rest

                        else if toTime > fromTime then
                            fromVolume + (toVolume - fromVolume) * (time - fromTime) / (toTime - fromTime)

                        else
                            toVolume


{-| `count` frames of 16-bit samples, from frame `from`. The loop is in the shape eco
compiles to a plain read loop (a count loop that conses each item as it is read).
-}
readFrames : Bytes -> Int -> Int -> Int -> FlatArray Int
readFrames samples channels from count =
    let
        n : Int
        n =
            count * channels

        read : ( Int, List Int ) -> Bytes.Decode.Decoder (Bytes.Decode.Step ( Int, List Int ) (List Int))
        read ( left, acc ) =
            if left <= 0 then
                Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse acc))

            else
                Bytes.Decode.signedInt16 Bytes.LE |> Bytes.Decode.map (\s -> Bytes.Decode.Loop ( left - 1, s :: acc ))

        decoder : Bytes.Decode.Decoder (List Int)
        decoder =
            Bytes.Decode.bytes (2 * channels * from) |> Bytes.Decode.andThen (\_ -> Bytes.Decode.loop ( n, [] ) read)
    in
    Bytes.Decode.decode decoder samples |> Maybe.withDefault [] |> FlatArray.fromList



-- ENCODING: between the program and the audio process (both this build), and as the host carries it


{-| The voices, as Effect.Audio carries them.
-}
encodeGraph : List Audio.Voice -> Bytes
encodeGraph voices =
    Bytes.Encode.encode (Postcard.list encodeVoice voices)


encodeVoice : Audio.Voice -> Bytes.Encode.Encoder
encodeVoice voice =
    Bytes.Encode.sequence
        [ Postcard.unsigned voice.source
        , Postcard.float64 voice.startTime
        , Postcard.float64 voice.startAt
        , Postcard.float64 voice.volume
        , Postcard.list (Postcard.list (\( t, v ) -> Bytes.Encode.sequence [ Postcard.float64 t, Postcard.float64 v ])) voice.volumeAt
        , Postcard.list (Postcard.list (\( t, v ) -> Bytes.Encode.sequence [ Postcard.float64 t, Postcard.float64 v ])) voice.rateAt
        , Postcard.maybe (\l -> Bytes.Encode.sequence [ Postcard.float64 l.loopStart, Postcard.float64 l.loopEnd ]) voice.loop
        ]


decodeGraph : Bytes -> Maybe (List Audio.Voice)
decodeGraph =
    Bytes.Decode.decode (Postcard.decodeList decodeVoice)


decodeVoice : Bytes.Decode.Decoder Audio.Voice
decodeVoice =
    Bytes.Decode.map5 (\( source, startTime ) startAt volume ( timelines, rates ) loop -> Audio.Voice source startTime startAt volume timelines rates loop)
        (Postcard.decodeTuple Postcard.decodeUnsigned Postcard.decodeFloat64)
        Postcard.decodeFloat64
        Postcard.decodeFloat64
        (Postcard.decodeTuple decodeLines decodeLines)
        (Postcard.decodeMaybe (Bytes.Decode.map2 (\s e -> { loopStart = s, loopEnd = e }) Postcard.decodeFloat64 Postcard.decodeFloat64))


decodeLines : Bytes.Decode.Decoder (List (List ( Float, Float )))
decodeLines =
    Postcard.decodeList (Postcard.decodeList (Postcard.decodeTuple Postcard.decodeFloat64 Postcard.decodeFloat64))


{-| A source, as the protocol's AudioSource (host/protocol/src/lib.rs).
-}
encodeSource : Audio.SourceData -> Bytes.Encode.Encoder
encodeSource source =
    Bytes.Encode.sequence
        [ Postcard.unsigned source.id
        , Postcard.unsigned source.sampleRate
        , Postcard.unsigned source.channels
        , Postcard.bytes source.samples
        ]


decodeSource : Bytes.Decode.Decoder Audio.SourceData
decodeSource =
    Bytes.Decode.map4 Audio.SourceData Postcard.decodeUnsigned Postcard.decodeUnsigned Postcard.decodeUnsigned Postcard.decodeBytes
