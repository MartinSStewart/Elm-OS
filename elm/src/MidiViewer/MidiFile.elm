module MidiViewer.MidiFile exposing (Song, SongNote, fromBytes)

{-| Standard MIDI files (.mid), read into the notes they play, each with its start and
end in milliseconds: what the MIDI app plays and draws.

The reading follows github.com/MartinSStewart/midi-viewer's Midi.elm (its header and
track decoders, running status kept from the last channel status byte, SysEx and meta
events cancelling it, the end-of-track event rather than the chunk length ending a
track), keeping only what playing needs: the notes, and the tempo changes that turn
ticks into time.

-}

import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode as Decode exposing (Decoder, Step(..))
import MidiViewer.Midi exposing (Channel, Note, Velocity)


type alias Song =
    { -- In the order they start.
      notes : List SongNote
    , -- When the last note ends.
      durationMs : Int
    }


type alias SongNote =
    { channel : Channel
    , note : Note
    , velocity : Velocity
    , startMs : Int
    , endMs : Int
    }


fromBytes : Bytes -> Result String Song
fromBytes data =
    case Decode.decode decodeFile data of
        Just ( header, tracks ) ->
            Ok (toSong header tracks)

        Nothing ->
            if Decode.decode (Decode.string 4) data == Just "MThd" then
                Err "It has a MIDI header, but the rest of the file couldn't be read."

            else
                Err "This isn't a MIDI file (it doesn't start with MThd)."



-- READING


type alias Header =
    { format : Int
    , trackCount : Int
    , division : Int
    }


{-| What playing needs of a track's events, at their tick from the track's start.
-}
type Event
    = On Channel Note Velocity
    | Off Channel Note
    | Tempo Int
    | Other


decodeFile : Decoder ( Header, List (List ( Int, Event )) )
decodeFile =
    decodeHeader
        |> Decode.andThen
            (\header ->
                if header.format > 2 || (header.format == 0 && header.trackCount /= 1) then
                    Decode.fail

                else
                    Decode.map (\tracks -> ( header, tracks )) (decodeRepeat header.trackCount decodeTrack)
            )


decodeHeader : Decoder Header
decodeHeader =
    decodeMagic "MThd" uint32
        |> Decode.andThen
            (\chunkSize ->
                if chunkSize < 6 then
                    Decode.fail

                else
                    Decode.map3 Header uint16 uint16 uint16
                        -- Quietly eat any extra bytes in a non-standard size chunk.
                        |> Decode.andThen (\header -> Decode.bytes (chunkSize - 6) |> Decode.map (\_ -> header))
            )


decodeTrack : Decoder (List ( Int, Event ))
decodeTrack =
    decodeMagic "MTrk" uint32
        -- The end-of-track event ends it rather than the chunk length.
        |> Decode.andThen (\_ -> Decode.loop { tick = 0, status = Nothing, events = [] } trackStep)


type alias TrackState =
    { tick : Int
    , status : Maybe Int
    , events : List ( Int, Event )
    }


trackStep : TrackState -> Decoder (Step TrackState (List ( Int, Event )))
trackStep state =
    varInt
        |> Decode.andThen
            (\delta ->
                let
                    tick =
                        state.tick + delta
                in
                Decode.unsignedInt8
                    |> Decode.andThen
                        (\byte ->
                            if byte < 0x80 then
                                -- Running status: the last channel status byte again, this
                                -- byte being its first data byte.
                                case state.status of
                                    Just status ->
                                        channelEvent status byte
                                            |> Decode.map
                                                (\event ->
                                                    Loop
                                                        { state
                                                            | tick = tick
                                                            , events = ( tick, event ) :: state.events
                                                        }
                                                )

                                    Nothing ->
                                        Decode.fail

                            else if byte < 0xF0 then
                                Decode.unsignedInt8
                                    |> Decode.andThen (channelEvent byte)
                                    |> Decode.map
                                        (\event ->
                                            Loop
                                                { tick = tick
                                                , status = Just byte
                                                , events = ( tick, event ) :: state.events
                                                }
                                        )

                            else if byte == 0xF0 || byte == 0xF7 then
                                -- SysEx: skipped, and it cancels running status.
                                varInt
                                    |> Decode.andThen Decode.bytes
                                    |> Decode.map (\_ -> Loop { state | tick = tick, status = Nothing })

                            else if byte == 0xFF then
                                Decode.map2
                                    Tuple.pair
                                    Decode.unsignedInt8
                                    (varInt |> Decode.andThen (\length -> decodeRepeat length Decode.unsignedInt8))
                                    |> Decode.map
                                        (\( metaType, payload ) ->
                                            case ( metaType, payload ) of
                                                ( 0x2F, _ ) ->
                                                    -- Kept so that notes still held end here.
                                                    Done (List.reverse (( tick, Other ) :: state.events))

                                                ( 0x51, [ a, b, c ] ) ->
                                                    Loop
                                                        { tick = tick
                                                        , status = Nothing
                                                        , events =
                                                            ( tick, Tempo (a * 65536 + b * 256 + c) )
                                                                :: state.events
                                                        }

                                                _ ->
                                                    Loop { state | tick = tick, status = Nothing }
                                        )

                            else
                                Decode.fail
                        )
            )


{-| A channel event whose status byte and first data byte have been read.
-}
channelEvent : Int -> Int -> Decoder Event
channelEvent status data1 =
    let
        channel =
            Bitwise.and 0x0F status
    in
    case Bitwise.and 0xF0 status of
        0x80 ->
            Decode.map (\_ -> Off channel data1) Decode.unsignedInt8

        0x90 ->
            Decode.map
                (\velocity ->
                    -- A note-on with velocity 0 is a note-off.
                    if velocity == 0 then
                        Off channel data1

                    else
                        On channel data1 velocity
                )
                Decode.unsignedInt8

        0xC0 ->
            Decode.succeed Other

        0xD0 ->
            Decode.succeed Other

        _ ->
            -- Aftertouch, control change, pitch bend: a second data byte.
            Decode.map (\_ -> Other) Decode.unsignedInt8


uint16 : Decoder Int
uint16 =
    Decode.unsignedInt16 Bytes.BE


uint32 : Decoder Int
uint32 =
    Decode.unsignedInt32 Bytes.BE


{-| A variable-length quantity: 7 bits a byte, the top bit set on all but the last.
-}
varInt : Decoder Int
varInt =
    Decode.loop ( 0, 0 )
        (\( total, count ) ->
            if count >= 4 then
                Decode.fail

            else
                Decode.unsignedInt8
                    |> Decode.map
                        (\byte ->
                            if byte < 0x80 then
                                Done (total * 128 + byte)

                            else
                                Loop ( total * 128 + byte - 0x80, count + 1 )
                        )
        )


decodeMagic : String -> Decoder a -> Decoder a
decodeMagic magic decoder =
    Decode.string (String.length magic)
        |> Decode.andThen
            (\found ->
                if found == magic then
                    decoder

                else
                    Decode.fail
            )


decodeRepeat : Int -> Decoder a -> Decoder (List a)
decodeRepeat count decoder =
    Decode.loop ( count, [] )
        (\( left, acc ) ->
            if left <= 0 then
                Decode.succeed (Done (List.reverse acc))

            else
                Decode.map (\x -> Loop ( left - 1, x :: acc )) decoder
        )



-- TIMING


{-| The tracks' notes, in milliseconds. Every track plays at once, with the tempo
changes of all of them (in a format 1 file, the first track has them).
-}
toSong : Header -> List (List ( Int, Event )) -> Song
toSong header tracks =
    let
        msAt =
            tickToMs header.division (List.concatMap (List.filterMap tempoChange) tracks |> List.sortBy Tuple.first)

        notes =
            List.concatMap (trackNotes msAt) tracks
                |> List.sortBy (\note -> ( note.startMs, note.note ))
    in
    { notes = notes
    , durationMs = List.foldl (\note longest -> max longest note.endMs) 0 notes
    }


tempoChange : ( Int, Event ) -> Maybe ( Int, Int )
tempoChange ( tick, event ) =
    case event of
        Tempo microsecondsPerBeat ->
            Just ( tick, microsecondsPerBeat )

        On _ _ _ ->
            Nothing

        Off _ _ ->
            Nothing

        Other ->
            Nothing


{-| Ticks into milliseconds, given the tempo changes (tick, microseconds a beat) in
order. The division is ticks a beat, or with its top bit set, SMPTE frames a second
and ticks a frame, which no tempo changes.
-}
tickToMs : Int -> List ( Int, Int ) -> Int -> Int
tickToMs division tempos =
    if division >= 0x8000 then
        let
            framesPerSecond =
                256 - Bitwise.shiftRightBy 8 division

            ticksPerFrame =
                max 1 (Bitwise.and 0xFF division)
        in
        \tick -> round (toFloat tick * 1000 / toFloat (framesPerSecond * ticksPerFrame))

    else
        let
            ticksPerBeat =
                toFloat (max 1 division)

            -- Each tempo's starting tick and its ms there; 120 beats a minute before any.
            segments : List { tick : Int, ms : Float, msPerTick : Float }
            segments =
                List.foldl
                    (\( tick, microseconds ) acc ->
                        case acc of
                            last :: _ ->
                                { tick = tick
                                , ms = last.ms + toFloat (tick - last.tick) * last.msPerTick
                                , msPerTick = toFloat microseconds / 1000 / ticksPerBeat
                                }
                                    :: acc

                            [] ->
                                []
                    )
                    [ { tick = 0, ms = 0, msPerTick = 500 / ticksPerBeat } ]
                    tempos
        in
        \tick ->
            case List.filter (\segment -> segment.tick <= tick) segments of
                segment :: _ ->
                    round (segment.ms + toFloat (tick - segment.tick) * segment.msPerTick)

                [] ->
                    0


{-| A track's notes: each note-on with the next note-off of its key and channel (or the
next note-on of it, or the track's end).
-}
trackNotes : (Int -> Int) -> List ( Int, Event ) -> List SongNote
trackNotes msAt events =
    let
        lastTick =
            List.foldl (\( tick, _ ) last -> max tick last) 0 events

        end channel note at ( held, done ) =
            let
                ( these, others ) =
                    List.partition (\h -> h.channel == channel && h.note == note) held
            in
            ( others
            , List.map
                (\h ->
                    { channel = h.channel
                    , note = h.note
                    , velocity = h.velocity
                    , startMs = msAt h.tick
                    , endMs = max (msAt h.tick) (msAt at)
                    }
                )
                these
                ++ done
            )

        ( stillHeld, finished ) =
            List.foldl
                (\( tick, event ) state ->
                    case event of
                        On channel note velocity ->
                            end channel note tick state
                                |> Tuple.mapFirst
                                    ((::) { channel = channel, note = note, velocity = velocity, tick = tick })

                        Off channel note ->
                            end channel note tick state

                        Tempo _ ->
                            state

                        Other ->
                            state
                )
                ( [], [] )
                events
    in
    List.foldl (\h state -> end h.channel h.note lastTick state) ( stillHeld, finished ) stillHeld
        |> Tuple.second
