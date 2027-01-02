module Audio exposing
    ( Audio, audio, audioWithConfig, audioDefaultConfig, PlayAudioConfig, LoopConfig, group, silence
    , scaleVolume, scaleVolumeAt, offsetBy, playbackRateAt, PlaybackRatePoint
    , Source, length, fromFile, fromWav, fromSamples
    , SourceContents(..), SourceData, sourceContents, Voice, voices
    )

{-| Sound, the way elm-audio (MartinSStewart/elm-audio) describes it: the program says
what should be playing, as a function of its Model (`Persist.Config`'s `audio`), and
never fills a buffer itself. Each sound has the wall-clock time it started at, so what
is heard at any moment follows from the description alone, however late the program
is to update it.

Unlike elm-audio, the playback rate isn't a setting that can be changed while a sound
plays (where the sound is would then depend on when the change happened, which isn't in
the description). It is a timeline instead (`playbackRateAt`), which has every change in
it, so where a sound is follows from the description alone here too.

The samples are worked out in Elm too, by a process of their own (AudioMix.elm), which
the host asks for the next few milliseconds at a time, so a slow frame in the program
doesn't make the sound stutter.


# Play audio

@docs Audio, audio, audioWithConfig, audioDefaultConfig, PlayAudioConfig, LoopConfig, group, silence


# Effects

@docs scaleVolume, scaleVolumeAt, offsetBy, playbackRateAt, PlaybackRatePoint


# Sources

@docs Source, length, fromFile, fromWav, fromSamples


# For Persist.elm and AudioMix.elm

@docs SourceContents, SourceData, sourceContents, Voice, voices

-}

import Audio.SourceId
import AudioFile exposing (AudioFile)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Duration exposing (Duration)
import SeqDict exposing (SeqDict)
import Time


{-| What should be playing.
-}
type Audio
    = Group (List Audio)
    | Basic { source : Source, startTime : Time.Posix, config : PlayAudioConfig }
    | ScaleVolume Float Audio
    | ScaleVolumeAt (List ( Time.Posix, Float )) Audio
    | PlaybackRateAt (List PlaybackRatePoint) Audio
    | Offset Duration Audio


{-| Something to play: samples (16-bit, at some sample rate, mono or stereo), or a file that
is decoded as it plays.
-}
type Source
    = Source SourceContents


type SourceContents
    = Samples SourceData
    | File AudioFile


{-| A source's samples (16-bit little-endian, the channels interleaved), and an id
worked out from them, by which the description refers to it (`Voice`).
-}
type alias SourceData =
    { id : Audio.SourceId.SourceId, sampleRate : Int, channels : Int, samples : Bytes }


{-| Where to start in the source, and whether to loop.
-}
type alias PlayAudioConfig =
    { loop : Maybe LoopConfig
    , startAt : Duration
    }


{-| Once the sound gets to `loopEnd` (from the start of the source), it carries on from
`loopStart`.
-}
type alias LoopConfig =
    { loopStart : Duration, loopEnd : Duration }


audioDefaultConfig : PlayAudioConfig
audioDefaultConfig =
    { loop = Nothing, startAt = Duration.seconds 0 }


{-| Play a source from its start, starting at this time.
-}
audio : Source -> Time.Posix -> Audio
audio source startTime =
    audioWithConfig audioDefaultConfig source startTime


audioWithConfig : PlayAudioConfig -> Source -> Time.Posix -> Audio
audioWithConfig config source startTime =
    Basic { source = source, startTime = startTime, config = config }


group : List Audio -> Audio
group =
    Group


silence : Audio
silence =
    Group []


{-| 1 keeps the volume, 0.5 halves it, 0 mutes it (as does anything less).
-}
scaleVolume : Float -> Audio -> Audio
scaleVolume scaleBy =
    ScaleVolume (max 0 scaleBy)


{-| Scales the volume by an amount that goes in straight lines between these points in
time: before the first, the first's, and after the last, the last's.
-}
scaleVolumeAt : List ( Time.Posix, Float ) -> Audio -> Audio
scaleVolumeAt points =
    ScaleVolumeAt
        (points |> List.map (Tuple.mapSecond (max 0)) |> List.sortBy (\( time, _ ) -> Time.posixToMillis time))


{-| From `startAt`, the playback rate goes in a straight line from what it was then to
`targetPlaybackRate`, over `duration` (0: at once), and stays there until the next point.
-}
type alias PlaybackRatePoint =
    { startAt : Time.Posix
    , targetPlaybackRate : Float
    , duration : Duration
    }


{-| Plays it faster (higher) or slower (lower), as the points say: 2 is twice as fast, an
octave up; 0 stops it where it is. Before the first point the rate is 1. Nested ones
multiply.

Where a sound is, at any moment, is how much of it the rates so far have played: so keep
the points that have passed, for as long as the sound plays. Dropping (or changing) one
makes the sound jump, as changing `startAt` would. Points in the future can be added and
changed freely.

-}
playbackRateAt : List PlaybackRatePoint -> Audio -> Audio
playbackRateAt =
    PlaybackRateAt


{-| The rate over time, as a line through (time, rate) points, the way `scaleVolumeAt`'s
volume is: holding the first point's before it and the last's after.
-}
rateLine : List PlaybackRatePoint -> List ( Float, Float )
rateLine points =
    List.sortBy (\point -> Time.posixToMillis point.startAt) points
        |> List.foldl
            (\point line ->
                let
                    start : Float
                    start =
                        toFloat (Time.posixToMillis point.startAt)

                    -- The rate when this point starts, from the ones before it.
                    from : Float
                    from =
                        lineAt start (List.reverse line)

                    before : List ( Float, Float )
                    before =
                        List.filter (\( time, _ ) -> time < start) line
                in
                ( start + max 0 (Duration.inMilliseconds point.duration), max 0 point.targetPlaybackRate )
                    :: ( start, from )
                    :: before
            )
            []
        |> List.reverse


{-| The value a line (sorted by time) has at time t: 1 without points.
-}
lineAt : Float -> List ( Float, Float ) -> Float
lineAt time line =
    case line of
        [] ->
            1

        ( fromTime, fromValue ) :: rest ->
            if time <= fromTime then
                fromValue

            else
                case rest of
                    [] ->
                        fromValue

                    ( toTime, toValue ) :: _ ->
                        if time >= toTime then
                            lineAt time rest

                        else if toTime > fromTime then
                            fromValue + (toValue - fromValue) * (time - fromTime) / (toTime - fromTime)

                        else
                            toValue


{-| Plays it later (or earlier) by this much, along with its `scaleVolumeAt` points.
-}
offsetBy : Duration -> Audio -> Audio
offsetBy =
    Offset


{-| How long the source plays for.
-}
length : Source -> Duration
length (Source contents) =
    case contents of
        Samples source ->
            Duration.seconds (toFloat (frameCount source) / toFloat (max 1 source.sampleRate))

        File file ->
            AudioFile.duration file


frameCount : SourceData -> Int
frameCount source =
    Bytes.width source.samples // (2 * max 1 source.channels)


{-| A sound file's sound, such as an MP3's (AudioFile.elm). It is read and decoded a little
ahead of what is heard, so a long one takes no more memory than a short one.
-}
fromFile : AudioFile -> Source
fromFile file =
    Source (File file)


{-| A WAV file's sound: 16-bit PCM, mono or stereo, at any sample rate.
-}
fromWav : Bytes -> Result String Source
fromWav bytes =
    case Bytes.Decode.decode wav bytes of
        Just (Ok ( format, data )) ->
            if format.audioFormat /= 1 then
                Err "it isn't PCM"

            else if format.bitsPerSample /= 16 then
                Err ("it has " ++ String.fromInt format.bitsPerSample ++ "-bit samples, not 16-bit")

            else if format.channels /= 1 && format.channels /= 2 then
                Err ("it has " ++ String.fromInt format.channels ++ " channels")

            else if format.sampleRate <= 0 then
                Err "its sample rate is 0"

            else
                Ok (makeSource format.sampleRate format.channels data)

        Just (Err error) ->
            Err error

        Nothing ->
            Err "it isn't a WAV file"


type alias Format =
    { audioFormat : Int, channels : Int, sampleRate : Int, bitsPerSample : Int }


wav : Bytes.Decode.Decoder (Result String ( Format, Bytes ))
wav =
    Bytes.Decode.map2 Tuple.pair (Bytes.Decode.string 4) (Bytes.Decode.unsignedInt32 Bytes.LE)
        |> Bytes.Decode.andThen
            (\( riff, _ ) ->
                if riff /= "RIFF" then
                    Bytes.Decode.fail

                else
                    Bytes.Decode.string 4
                        |> Bytes.Decode.andThen
                            (\wave ->
                                if wave /= "WAVE" then
                                    Bytes.Decode.fail

                                else
                                    Bytes.Decode.loop Nothing chunk
                            )
            )


{-| The chunks after "WAVE", up to the data chunk, keeping the format chunk.
-}
chunk : Maybe Format -> Bytes.Decode.Decoder (Bytes.Decode.Step (Maybe Format) (Result String ( Format, Bytes )))
chunk format =
    Bytes.Decode.map2 Tuple.pair (Bytes.Decode.string 4) (Bytes.Decode.unsignedInt32 Bytes.LE)
        |> Bytes.Decode.andThen
            (\( name, size ) ->
                case name of
                    "fmt " ->
                        Bytes.Decode.map4 Format
                            (Bytes.Decode.unsignedInt16 Bytes.LE)
                            (Bytes.Decode.unsignedInt16 Bytes.LE)
                            (Bytes.Decode.unsignedInt32 Bytes.LE)
                            (Bytes.Decode.unsignedInt32 Bytes.LE
                                |> Bytes.Decode.andThen (\_ -> Bytes.Decode.unsignedInt16 Bytes.LE)
                                |> Bytes.Decode.andThen (\_ -> Bytes.Decode.unsignedInt16 Bytes.LE)
                            )
                            |> Bytes.Decode.andThen
                                (\read ->
                                    skip (size - 16 + modBy 2 size)
                                        |> Bytes.Decode.map (\_ -> Bytes.Decode.Loop (Just read))
                                )

                    "data" ->
                        case format of
                            Just read ->
                                Bytes.Decode.bytes size
                                    |> Bytes.Decode.map (\data -> Bytes.Decode.Done (Ok ( read, data )))

                            Nothing ->
                                Bytes.Decode.succeed (Bytes.Decode.Done (Err "its data comes before its format"))

                    _ ->
                        skip (size + modBy 2 size) |> Bytes.Decode.map (\_ -> Bytes.Decode.Loop format)
            )


skip : Int -> Bytes.Decode.Decoder ()
skip n =
    if n <= 0 then
        Bytes.Decode.succeed ()

    else
        Bytes.Decode.bytes n |> Bytes.Decode.map (\_ -> ())


{-| A mono sound from its samples, from -1 to 1 (anything past those is clipped).
-}
fromSamples : Int -> List Float -> Source
fromSamples sampleRate samples =
    makeSource sampleRate
        1
        (Bytes.Encode.encode
            (Bytes.Encode.sequence
                (List.map (\s -> Bytes.Encode.signedInt16 Bytes.LE (round (32767 * clamp -1 1 s))) samples)
            )
        )


makeSource : Int -> Int -> Bytes -> Source
makeSource sampleRate channels samples =
    Source
        (Samples
            { id = Audio.SourceId.fromInt (sourceId sampleRate channels samples)
            , sampleRate = sampleRate
            , channels = channels
            , samples = samples
            }
        )


{-| An id for a source, from its sample rate, channels, length, and up to about 4,000
of its samples, evenly spread (reading all of a song's would take a while). Two
different sources that only differ in the samples in between would share an id, and
the second would play the first's sound.
-}
sourceId : Int -> Int -> Bytes -> Int
sourceId sampleRate channels samples =
    let
        width : Int
        width =
            Bytes.width samples

        count : Int
        count =
            min 4096 (width // 2)

        -- Bytes between the samples read: a whole number of samples.
        gap : Int
        gap =
            if count <= 1 then
                0

            else
                2 * ((width // 2 - count) // (count - 1))

        step : Int -> Int -> Int
        step h x =
            -- 33 * h + x, kept to 32 bits; small enough for the JavaScript build's floats too.
            modBy 4294967296 (33 * h + x)

        read : ( Int, Int ) -> Bytes.Decode.Decoder (Bytes.Decode.Step ( Int, Int ) Int)
        read ( left, h ) =
            if left <= 0 then
                Bytes.Decode.succeed (Bytes.Decode.Done h)

            else
                Bytes.Decode.unsignedInt16 Bytes.LE
                    |> Bytes.Decode.andThen
                        (\x ->
                            if left == 1 then
                                Bytes.Decode.succeed (Bytes.Decode.Done (step h x))

                            else
                                skip gap |> Bytes.Decode.map (\_ -> Bytes.Decode.Loop ( left - 1, step h x ))
                        )

        start : Int
        start =
            List.foldl (\x h -> step h x) 5381 [ sampleRate, channels, Bitwise.and width 0xFFFF, width // 65536 ]
    in
    Bytes.Decode.decode (Bytes.Decode.loop ( count, start ) read) samples |> Maybe.withDefault start


sourceContents : Source -> SourceContents
sourceContents (Source contents) =
    contents


contentsId : Source -> Audio.SourceId.SourceId
contentsId (Source contents) =
    case contents of
        Samples source ->
            source.id

        File file ->
            AudioFile.id file


{-| One sound playing, with everything above it applied: what AudioMix.elm plays. Times
are wall-clock milliseconds (`Time.posixToMillis`), the others milliseconds into the
source.
-}
type alias Voice =
    { source : Audio.SourceId.SourceId
    , startTime : Float
    , startAt : Float
    , volume : Float
    , volumeAt : List (List ( Float, Float ))
    , -- Playback rate lines (wall-clock ms, rate), multiplied.
      rateAt : List (List ( Float, Float ))
    , loop : Maybe { loopStart : Float, loopEnd : Float }
    }


{-| The sounds playing, and their sources by id.
-}
voices : Audio -> ( List Voice, SeqDict Audio.SourceId.SourceId Source )
voices audio_ =
    let
        go :
            Audio
            -> ( List Voice, SeqDict Audio.SourceId.SourceId Source )
            -> ( List Voice, SeqDict Audio.SourceId.SourceId Source )
        go a ( acc, sources ) =
            case a of
                Group list ->
                    List.foldl go ( acc, sources ) list

                Basic basic ->
                    let
                        id : Audio.SourceId.SourceId
                        id =
                            contentsId basic.source
                    in
                    ( { source = id
                      , startTime = toFloat (Time.posixToMillis basic.startTime)
                      , startAt = Duration.inMilliseconds basic.config.startAt
                      , volume = 1
                      , volumeAt = []
                      , rateAt = []
                      , loop =
                            basic.config.loop
                                |> Maybe.map
                                    (\loop ->
                                        { loopStart = Duration.inMilliseconds loop.loopStart
                                        , loopEnd = Duration.inMilliseconds loop.loopEnd
                                        }
                                    )
                      }
                        :: acc
                    , SeqDict.insert id basic.source sources
                    )

                ScaleVolume by inner ->
                    under (\v -> { v | volume = by * v.volume }) inner ( acc, sources )

                ScaleVolumeAt points inner ->
                    let
                        timeline : List ( Float, Float )
                        timeline =
                            List.map (\( time, volume ) -> ( toFloat (Time.posixToMillis time), volume )) points
                    in
                    under (\v -> { v | volumeAt = timeline :: v.volumeAt }) inner ( acc, sources )

                PlaybackRateAt points inner ->
                    let
                        line : List ( Float, Float )
                        line =
                            rateLine points
                    in
                    under (\v -> { v | rateAt = line :: v.rateAt }) inner ( acc, sources )

                Offset by inner ->
                    let
                        ms : Float
                        ms =
                            Duration.inMilliseconds by
                    in
                    under
                        (\v ->
                            { v
                                | startTime = v.startTime + ms
                                , volumeAt = List.map (List.map (Tuple.mapFirst ((+) ms))) v.volumeAt
                                , rateAt = List.map (List.map (Tuple.mapFirst ((+) ms))) v.rateAt
                            }
                        )
                        inner
                        ( acc, sources )

        under :
            (Voice -> Voice)
            -> Audio
            -> ( List Voice, SeqDict Audio.SourceId.SourceId Source )
            -> ( List Voice, SeqDict Audio.SourceId.SourceId Source )
        under f inner ( acc, sources ) =
            let
                ( innerVoices, innerSources ) =
                    go inner ( [], sources )
            in
            ( List.map f innerVoices ++ acc, innerSources )
    in
    go audio_ ( [], SeqDict.empty ) |> Tuple.mapFirst List.reverse
