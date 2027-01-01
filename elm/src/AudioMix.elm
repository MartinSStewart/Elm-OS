module AudioMix exposing
    ( Mixer, Source, Graph, init, setGraph, mix, playsAfter
    , playsFiles, decodeAhead
    , encodeGraph, decodeGraph, encodeSource, decodeSource
    )

{-| The audio process (host/init/src/audio.rs): this same build, started again, which
keeps the latest description of what should be playing (Audio.elm's voices, and their
sources) and works out the samples, a few milliseconds at a time, when the host asks
for them. The host writes them to the sound card.

It is a process of its own so that a slow frame (or a garbage collection) in the
program doesn't keep the host waiting for samples, which would be heard as a gap. Its
heap is small, so its own pauses are short.

@docs Mixer, Source, Graph, init, setGraph, mix, playsAfter
@docs playsFiles, decodeAhead
@docs encodeGraph, decodeGraph, encodeSource, decodeSource

-}

import Audio
import Audio.SourceId
import AudioFile exposing (AudioFile)
import AudioStream
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import FlatArray exposing (FlatArray)
import Postcard
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Set exposing (Set)


{-| The voices playing, and the sources they play, by id.
-}
type alias Mixer =
    { sources : SeqDict Audio.SourceId.SourceId Source, voices : List Audio.Voice }


{-| What a voice plays: samples, or a file and what is decoded of it.
-}
type Source
    = Samples Audio.SourceData
    | File AudioStream.Stream


{-| What Effect.Audio carries, but for the sources made of samples: the voices, and the files
they play that weren't in the last one.
-}
type alias Graph =
    { voices : List Audio.Voice, files : List AudioFile }


init : Mixer
init =
    { sources = SeqDict.empty, voices = [] }


{-| A new description: the voices, and the sources they play that weren't in the last
one (Persist.elm sends each source once while the voices play it). Sources no voice
plays any more are dropped.
-}
setGraph : Graph -> List Audio.SourceData -> Mixer -> Mixer
setGraph graph newSources mixer =
    let
        used : SeqSet Audio.SourceId.SourceId
        used =
            SeqSet.fromList (List.map .source graph.voices)

        withSamples : SeqDict Audio.SourceId.SourceId Source
        withSamples =
            List.foldl (\source -> SeqDict.insert source.id (Samples source)) mixer.sources newSources

        sources : SeqDict Audio.SourceId.SourceId Source
        sources =
            List.foldl
                (\file -> SeqDict.insert (AudioFile.id file) (File (AudioStream.open file)))
                withSamples
                graph.files
    in
    { sources = SeqDict.filter (\id _ -> SeqSet.member id used) sources, voices = graph.voices }


{-| What a voice needs to know of its source: `frames` samples of each of its channels.
-}
type alias Format =
    { sampleRate : Int, channels : Int, frames : Int }


format : Source -> Format
format source =
    case source of
        Samples data ->
            { sampleRate = max 1 data.sampleRate
            , channels = max 1 data.channels
            , frames = Bytes.width data.samples // (2 * max 1 data.channels)
            }

        File stream ->
            let
                file : AudioFile
                file =
                    AudioStream.file stream
            in
            { sampleRate = max 1 (AudioFile.sampleRate file)
            , channels = AudioFile.channels file
            , frames = AudioFile.sampleCount file
            }


lengthMs : Format -> Float
lengthMs sourceFormat =
    toFloat sourceFormat.frames * 1000 / toFloat sourceFormat.sampleRate


{-| The samples for `frames` frames at `sampleRate`, the first heard at `startMs` (wall
clock, as `Time.posixToMillis`, but with a fraction): 16-bit little-endian, left and
right. The Mixer it gives has the parts of files this had to decode, for the next one.
-}
mix : { startMs : Float, frames : Int, sampleRate : Int } -> Mixer -> ( Bytes, Mixer )
mix request mixer =
    let
        ( playing, sources ) =
            List.foldl
                (\voice ( done, before ) ->
                    case SeqDict.get voice.source before of
                        Just source ->
                            if playsDuring request voice (format source) then
                                case voiceSamples request voice source of
                                    Just ( samples, after ) ->
                                        ( samples :: done
                                        , case after of
                                            Samples _ ->
                                                before

                                            File _ ->
                                                SeqDict.insert voice.source after before
                                        )

                                    Nothing ->
                                        ( done, before )

                            else
                                ( done, before )

                        Nothing ->
                            ( done, before )
                )
                ( [], mixer.sources )
                mixer.voices
    in
    ( case List.reverse playing of
        [] ->
            Bytes.Encode.encode
                (Bytes.Encode.sequence (List.repeat (2 * request.frames) (Bytes.Encode.signedInt16 Bytes.LE 0)))

        first :: rest ->
            Bytes.Encode.encode
                (Bytes.Encode.sequence
                    (List.map
                        (\( l, r ) ->
                            Bytes.Encode.sequence
                                [ Bytes.Encode.signedInt16 Bytes.LE (toSample l)
                                , Bytes.Encode.signedInt16 Bytes.LE (toSample r)
                                ]
                        )
                        (List.foldl
                            (List.map2 (\( leftA, rightA ) ( leftB, rightB ) -> ( leftA + leftB, rightA + rightB )))
                            first
                            rest
                        )
                    )
                )
    , { mixer | sources = sources }
    )


{-| Whether any voice plays a file, so that `decodeAhead` has something to do.
-}
playsFiles : Mixer -> Bool
playsFiles mixer =
    List.any
        (\source ->
            case source of
                Samples _ ->
                    False

                File _ ->
                    True
        )
        (SeqDict.values mixer.sources)


{-| Decodes the first part of a file that will be heard from wall-clock time `fromMs` on and
isn't decoded yet, if one will within `aheadMs`: one part (some 25 ms of sound) at a time,
between the host's requests, so that none of them has to wait for it. Forgets the parts that
won't be heard in that time.
-}
decodeAhead : Float -> Mixer -> Mixer
decodeAhead fromMs mixer =
    let
        -- The parts each voice will play, the soonest first.
        needed : List ( Audio.SourceId.SourceId, Int )
        needed =
            List.range 0 (aheadMs // aheadStepMs)
                |> List.concatMap
                    (\step ->
                        List.filterMap
                            (\voice ->
                                case SeqDict.get voice.source mixer.sources of
                                    Just (File stream) ->
                                        neededBlock voice stream (fromMs + toFloat (step * aheadStepMs))
                                            |> Maybe.map (Tuple.pair voice.source)

                                    Just (Samples _) ->
                                        Nothing

                                    Nothing ->
                                        Nothing
                            )
                            mixer.voices
                    )

        isMissing : ( Audio.SourceId.SourceId, Int ) -> Bool
        isMissing ( id, block ) =
            case SeqDict.get id mixer.sources of
                Just (File stream) ->
                    not (AudioStream.isReady block stream)

                Just (Samples _) ->
                    False

                Nothing ->
                    False

        missing : Maybe ( Audio.SourceId.SourceId, Int )
        missing =
            List.filter isMissing needed |> List.head

        blocksOf : Audio.SourceId.SourceId -> Set Int
        blocksOf id =
            List.filter (\( source, _ ) -> source == id) needed |> List.map Tuple.second |> Set.fromList
    in
    { mixer
        | sources =
            SeqDict.map
                (\id source ->
                    case source of
                        Samples _ ->
                            source

                        File stream ->
                            File
                                (AudioStream.keepOnly (blocksOf id)
                                    (case missing of
                                        Just ( missingId, block ) ->
                                            if missingId == id then
                                                AudioStream.prepare block stream

                                            else
                                                stream

                                        Nothing ->
                                            stream
                                    )
                                )
                )
                mixer.sources
    }


{-| How far ahead files are decoded, looking at a moment every `aheadStepMs`.
-}
aheadMs : Int
aheadMs =
    500


aheadStepMs : Int
aheadStepMs =
    10


{-| The part of its file a voice plays at a wall-clock time, if it plays then.
-}
neededBlock : Audio.Voice -> AudioStream.Stream -> Float -> Maybe Int
neededBlock voice stream t =
    let
        streamFormat : Format
        streamFormat =
            format (File stream)
    in
    position
        voice
        (lengthMs streamFormat)
        (voiceLoop voice (lengthMs streamFormat))
        t
        (sourceMs voice (max voice.startTime t))
        |> Maybe.map
            (\ms ->
                AudioStream.file stream
                    |> AudioFile.blockAt
                        (min (streamFormat.frames - 1) (floor (ms * toFloat streamFormat.sampleRate / 1000)))
                    |> .block
            )


{-| Whether any voice plays at or after wall-clock time `t` (ms): one that loops, or
hasn't got to its source's end. When none does, the host can stop the sound card.
-}
playsAfter : Float -> Mixer -> Bool
playsAfter t mixer =
    List.any
        (\voice ->
            case SeqDict.get voice.source mixer.sources of
                Just source ->
                    case voice.loop of
                        Just _ ->
                            True

                        Nothing ->
                            -- Not at its end yet, and not stopped for good (a rate of 0
                            -- from its last point on).
                            sourceMs voice t
                                < lengthMs (format source)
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
playsDuring : { startMs : Float, frames : Int, sampleRate : Int } -> Audio.Voice -> Format -> Bool
playsDuring request voice sourceFormat =
    case voice.loop of
        Just _ ->
            True

        Nothing ->
            let
                endMs : Float
                endMs =
                    request.startMs + toFloat request.frames * 1000 / toFloat (max 1 request.sampleRate)
            in
            endMs
                > voice.startTime
                && sourceMs voice endMs
                > 0
                && sourceMs voice (max voice.startTime request.startMs)
                < lengthMs sourceFormat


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
                            :: (List.concatMap (List.map Tuple.first) voice.rateAt
                                    |> List.filter (\time -> time > a && time < b)
                                    |> List.sort
                               )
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


{-| The voice's loop, cut to its source; Nothing if there is nothing in it.
-}
voiceLoop : Audio.Voice -> Float -> Maybe { loopStart : Float, loopEnd : Float }
voiceLoop voice length =
    voice.loop
        |> Maybe.map (\l -> { loopStart = max 0 l.loopStart, loopEnd = min length l.loopEnd })
        |> Maybe.andThen
            (\l ->
                if l.loopEnd > l.loopStart then
                    Just l

                else
                    Nothing
            )


{-| Where in its source (ms) a voice is at wall-clock time `t`, if it is playing: `p` is
where it would be if it didn't loop (`sourceMs`).
-}
position : Audio.Voice -> Float -> Maybe { loopStart : Float, loopEnd : Float } -> Float -> Float -> Maybe Float
position voice length loop t p =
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
                if p < 0 || p >= length then
                    Nothing

                else
                    Just p


{-| One voice's left and right samples, and its source with what had to be decoded for them;
or Nothing when it is silent all through.
-}
voiceSamples :
    { startMs : Float, frames : Int, sampleRate : Int }
    -> Audio.Voice
    -> Source
    -> Maybe ( List ( Float, Float ), Source )
voiceSamples request voice source =
    let
        msPerFrame : Float
        msPerFrame =
            1000 / toFloat request.sampleRate

        sourceFormat : Format
        sourceFormat =
            format source

        length : Float
        length =
            lengthMs sourceFormat

        endMs : Float
        endMs =
            request.startMs + toFloat request.frames * msPerFrame

        loop : Maybe { loopStart : Float, loopEnd : Float }
        loop =
            voiceLoop voice length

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
                    let
                        -- Taken from the start first: wall-clock times only have steps of 0.0002 ms,
                        -- so doing it for each frame would shift each by its own little bit.
                        first : Float
                        first =
                            voice.startAt + (request.startMs - voice.startTime)
                    in
                    List.map (\i -> first + toFloat i * msPerFrame) (List.range 0 (request.frames - 1))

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

        -- Frames into the source, with a fraction.
        frames : List (Maybe Float)
        frames =
            List.map2
                (\i p ->
                    position voice length loop (frameTime i) p
                        |> Maybe.map (\at -> at * toFloat sourceFormat.sampleRate / 1000)
                )
                (List.range 0 (request.frames - 1))
                unlooped

        indexes : List Int
        indexes =
            List.filterMap (Maybe.map floor) frames
    in
    if endMs <= voice.startTime || sourceFormat.frames == 0 then
        Nothing

    else
        case indexes of
            [] ->
                Nothing

            firstIndex :: otherIndexes ->
                let
                    ( sample, after ) =
                        case source of
                            Samples data ->
                                ( sampleReader data
                                    sourceFormat
                                    (List.foldl min firstIndex otherIndexes)
                                    (List.foldl max firstIndex otherIndexes + 1)
                                , source
                                )

                            File stream ->
                                fileReader stream sourceFormat indexes

                    gainAt : Float -> Float
                    gainAt t =
                        List.foldl (\timeline g -> g * volumeAt t timeline) voice.volume voice.volumeAt
                in
                Just
                    ( List.indexedMap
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
                                    if sourceFormat.channels == 1 then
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
                    , after
                    )


{-| Reads samples (a channel's, by frame, from -32768 to 32767) of the frames from `from` to `to`
and the source's last.
-}
sampleReader : Audio.SourceData -> Format -> Int -> Int -> (Int -> Int -> Float)
sampleReader source sourceFormat from to =
    let
        first : Int
        first =
            clamp 0 (sourceFormat.frames - 1) from

        last : Int
        last =
            clamp 0 (sourceFormat.frames - 1) to

        window : FlatArray Int
        window =
            readFrames source.samples sourceFormat.channels first (last - first + 1)
    in
    \channel frame ->
        FlatArray.get ((clamp first last frame - first) * sourceFormat.channels + channel) window
            |> Maybe.withDefault 0
            |> toFloat


{-| The same for a file, of these frames and the one after each, decoding the parts of it
that aren't yet.
-}
fileReader : AudioStream.Stream -> Format -> List Int -> ( Int -> Int -> Float, Source )
fileReader stream sourceFormat indexes =
    let
        blocks : List Int
        blocks =
            List.foldl
                (\index done ->
                    let
                        block : Int
                        block =
                            blockOf index
                    in
                    -- Neighbours are nearly always in the same one.
                    if List.member block done then
                        done

                    else
                        block :: done
                )
                -- The one after the last might be in the next.
                (List.reverse indexes |> List.take 1 |> List.map (\index -> blockOf (index + 1)))
                indexes

        blockOf : Int -> Int
        blockOf index =
            AudioStream.file stream |> AudioFile.blockAt (clamp 0 (sourceFormat.frames - 1) index) |> .block

        ready : AudioStream.Stream
        ready =
            List.foldl AudioStream.prepare stream (List.sort blocks)
    in
    ( \channel frame -> 32768 * AudioStream.sampleAt channel (clamp 0 (sourceFormat.frames - 1) frame) ready
    , File ready
    )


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


{-| The graph, as Effect.Audio carries it (`onDisk`: AudioFile.encode).
-}
encodeGraph : { onDisk : Bool } -> Graph -> Bytes
encodeGraph place graph =
    Bytes.Encode.encode
        (Bytes.Encode.sequence
            [ Postcard.list encodeVoice graph.voices
            , Postcard.list (AudioFile.encode place) graph.files
            ]
        )


encodeVoice : Audio.Voice -> Bytes.Encode.Encoder
encodeVoice voice =
    Bytes.Encode.sequence
        [ Postcard.unsigned (Audio.SourceId.toInt voice.source)
        , Postcard.float64 voice.startTime
        , Postcard.float64 voice.startAt
        , Postcard.float64 voice.volume
        , Postcard.list
            (Postcard.list (\( t, v ) -> Bytes.Encode.sequence [ Postcard.float64 t, Postcard.float64 v ]))
            voice.volumeAt
        , Postcard.list
            (Postcard.list (\( t, v ) -> Bytes.Encode.sequence [ Postcard.float64 t, Postcard.float64 v ]))
            voice.rateAt
        , Postcard.maybe
            (\l -> Bytes.Encode.sequence [ Postcard.float64 l.loopStart, Postcard.float64 l.loopEnd ])
            voice.loop
        ]


decodeGraph : Bytes -> Maybe Graph
decodeGraph =
    Bytes.Decode.decode
        (Bytes.Decode.map2 (\voices files -> { voices = voices, files = List.filterMap identity files })
            (Postcard.decodeList decodeVoice)
            (Postcard.decodeList AudioFile.decode)
        )


decodeVoice : Bytes.Decode.Decoder Audio.Voice
decodeVoice =
    Bytes.Decode.map5
        (\( source, startTime ) startAt volume ( timelines, rates ) loop ->
            Audio.Voice source startTime startAt volume timelines rates loop
        )
        (Postcard.decodeTuple (Bytes.Decode.map Audio.SourceId.fromInt Postcard.decodeUnsigned) Postcard.decodeFloat64)
        Postcard.decodeFloat64
        Postcard.decodeFloat64
        (Postcard.decodeTuple decodeLines decodeLines)
        (Postcard.decodeMaybe
            (Bytes.Decode.map2 (\s e -> { loopStart = s, loopEnd = e }) Postcard.decodeFloat64 Postcard.decodeFloat64)
        )


decodeLines : Bytes.Decode.Decoder (List (List ( Float, Float )))
decodeLines =
    Postcard.decodeList (Postcard.decodeList (Postcard.decodeTuple Postcard.decodeFloat64 Postcard.decodeFloat64))


{-| A source, as the protocol's AudioSource (host/protocol/src/lib.rs).
-}
encodeSource : Audio.SourceData -> Bytes.Encode.Encoder
encodeSource source =
    Bytes.Encode.sequence
        [ Postcard.unsigned (Audio.SourceId.toInt source.id)
        , Postcard.unsigned source.sampleRate
        , Postcard.unsigned source.channels
        , Postcard.bytes source.samples
        ]


decodeSource : Bytes.Decode.Decoder Audio.SourceData
decodeSource =
    Bytes.Decode.map4
        Audio.SourceData
        (Bytes.Decode.map Audio.SourceId.fromInt Postcard.decodeUnsigned)
        Postcard.decodeUnsigned
        Postcard.decodeUnsigned
        Postcard.decodeBytes
