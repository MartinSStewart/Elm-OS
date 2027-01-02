module MidiViewer.MidiFile exposing (Event(..), Song, SongNote, fromBytes, timedEvents)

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
import Bytes.Decode
import MidiViewer.Midi


type alias Song =
    { -- In the order they start.
      notes : List SongNote
    , -- When the last note ends.
      durationMs : Int
    }


type alias SongNote =
    { channel : MidiViewer.Midi.Channel
    , note : MidiViewer.Midi.Note
    , velocity : MidiViewer.Midi.Velocity
    , startMs : Int
    , endMs : Int
    }


fromBytes : Bytes -> Result String Song
fromBytes data =
    case Bytes.Decode.decode decodeFile data of
        Just ( header, tracks ) ->
            Ok (toSong header tracks)

        Nothing ->
            if Bytes.Decode.decode (Bytes.Decode.string 4) data == Just "MThd" then
                Err "It has a MIDI header, but the rest of the file couldn't be read."

            else
                Err "This isn't a MIDI file (it doesn't start with MThd)."



-- READING


type alias Header =
    { format : Int
    , trackCount : Int
    , division : Int
    }


{-| What a track says. The MIDI app needs the notes and the tempo, and Doom's music (ElmDoom.Audio.Music) all of them.
-}
type Event
    = On MidiViewer.Midi.Channel MidiViewer.Midi.Note MidiViewer.Midi.Velocity
    | Off MidiViewer.Midi.Channel MidiViewer.Midi.Note
      -- A controller's number and its value.
    | Control MidiViewer.Midi.Channel Int Int
      -- The instrument, from 0.
    | Program MidiViewer.Midi.Channel Int
      -- From 0 to 16383, with 8192 for none.
    | PitchBend MidiViewer.Midi.Channel Int
      -- Microseconds a beat.
    | Tempo Int
    | Other


decodeFile : Bytes.Decode.Decoder ( Header, List (List ( Int, Event )) )
decodeFile =
    decodeHeader
        |> Bytes.Decode.andThen
            (\header ->
                if header.format > 2 || (header.format == 0 && header.trackCount /= 1) then
                    Bytes.Decode.fail

                else
                    Bytes.Decode.map (\tracks -> ( header, tracks )) (decodeRepeat header.trackCount decodeTrack)
            )


decodeHeader : Bytes.Decode.Decoder Header
decodeHeader =
    decodeMagic "MThd" uint32
        |> Bytes.Decode.andThen
            (\chunkSize ->
                if chunkSize < 6 then
                    Bytes.Decode.fail

                else
                    Bytes.Decode.map3 Header uint16 uint16 uint16
                        -- Quietly eat any extra bytes in a non-standard size chunk.
                        |> Bytes.Decode.andThen
                            (\header -> Bytes.Decode.bytes (chunkSize - 6) |> Bytes.Decode.map (\_ -> header))
            )


decodeTrack : Bytes.Decode.Decoder (List ( Int, Event ))
decodeTrack =
    decodeMagic "MTrk" uint32
        -- The end-of-track event ends it rather than the chunk length.
        |> Bytes.Decode.andThen (\_ -> Bytes.Decode.loop { tick = 0, status = Nothing, events = [] } trackStep)


type alias TrackState =
    { tick : Int
    , status : Maybe Int
    , events : List ( Int, Event )
    }


trackStep : TrackState -> Bytes.Decode.Decoder (Bytes.Decode.Step TrackState (List ( Int, Event )))
trackStep state =
    varInt
        |> Bytes.Decode.andThen
            (\delta ->
                let
                    tick =
                        state.tick + delta
                in
                Bytes.Decode.unsignedInt8
                    |> Bytes.Decode.andThen
                        (\byte ->
                            if byte < 0x80 then
                                -- Running status: the last channel status byte again, this
                                -- byte being its first data byte.
                                case state.status of
                                    Just status ->
                                        channelEvent status byte
                                            |> Bytes.Decode.map
                                                (\event ->
                                                    Bytes.Decode.Loop
                                                        { state
                                                            | tick = tick
                                                            , events = ( tick, event ) :: state.events
                                                        }
                                                )

                                    Nothing ->
                                        Bytes.Decode.fail

                            else if byte < 0xF0 then
                                Bytes.Decode.unsignedInt8
                                    |> Bytes.Decode.andThen (channelEvent byte)
                                    |> Bytes.Decode.map
                                        (\event ->
                                            Bytes.Decode.Loop
                                                { tick = tick
                                                , status = Just byte
                                                , events = ( tick, event ) :: state.events
                                                }
                                        )

                            else if byte == 0xF0 || byte == 0xF7 then
                                -- SysEx: skipped, and it cancels running status.
                                varInt
                                    |> Bytes.Decode.andThen Bytes.Decode.bytes
                                    |> Bytes.Decode.map
                                        (\_ -> Bytes.Decode.Loop { state | tick = tick, status = Nothing })

                            else if byte == 0xFF then
                                Bytes.Decode.map2
                                    Tuple.pair
                                    Bytes.Decode.unsignedInt8
                                    (varInt
                                        |> Bytes.Decode.andThen
                                            (\length -> decodeRepeat length Bytes.Decode.unsignedInt8)
                                    )
                                    |> Bytes.Decode.map
                                        (\( metaType, payload ) ->
                                            case ( metaType, payload ) of
                                                ( 0x2F, _ ) ->
                                                    -- Kept so that notes still held end here.
                                                    Bytes.Decode.Done (List.reverse (( tick, Other ) :: state.events))

                                                ( 0x51, [ a, b, c ] ) ->
                                                    Bytes.Decode.Loop
                                                        { tick = tick
                                                        , status = Nothing
                                                        , events =
                                                            ( tick, Tempo (a * 65536 + b * 256 + c) )
                                                                :: state.events
                                                        }

                                                _ ->
                                                    Bytes.Decode.Loop { state | tick = tick, status = Nothing }
                                        )

                            else
                                Bytes.Decode.fail
                        )
            )


{-| A channel event whose status byte and first data byte have been read.
-}
channelEvent : Int -> Int -> Bytes.Decode.Decoder Event
channelEvent status data1 =
    let
        channel =
            Bitwise.and 0x0F status
    in
    case Bitwise.and 0xF0 status of
        0x80 ->
            Bytes.Decode.map (\_ -> Off channel data1) Bytes.Decode.unsignedInt8

        0x90 ->
            Bytes.Decode.map
                (\velocity ->
                    -- A note-on with velocity 0 is a note-off.
                    if velocity == 0 then
                        Off channel data1

                    else
                        On channel data1 velocity
                )
                Bytes.Decode.unsignedInt8

        0xB0 ->
            Bytes.Decode.map (Control channel data1) Bytes.Decode.unsignedInt8

        0xC0 ->
            Bytes.Decode.succeed (Program channel data1)

        0xE0 ->
            Bytes.Decode.map (\high -> PitchBend channel (128 * high + data1)) Bytes.Decode.unsignedInt8

        0xD0 ->
            Bytes.Decode.succeed Other

        _ ->
            -- Aftertouch: a second data byte.
            Bytes.Decode.map (\_ -> Other) Bytes.Decode.unsignedInt8


uint16 : Bytes.Decode.Decoder Int
uint16 =
    Bytes.Decode.unsignedInt16 Bytes.BE


uint32 : Bytes.Decode.Decoder Int
uint32 =
    Bytes.Decode.unsignedInt32 Bytes.BE


{-| A variable-length quantity: 7 bits a byte, the top bit set on all but the last.
-}
varInt : Bytes.Decode.Decoder Int
varInt =
    Bytes.Decode.loop ( 0, 0 )
        (\( total, count ) ->
            if count >= 4 then
                Bytes.Decode.fail

            else
                Bytes.Decode.unsignedInt8
                    |> Bytes.Decode.map
                        (\byte ->
                            if byte < 0x80 then
                                Bytes.Decode.Done (total * 128 + byte)

                            else
                                Bytes.Decode.Loop ( total * 128 + byte - 0x80, count + 1 )
                        )
        )


decodeMagic : String -> Bytes.Decode.Decoder a -> Bytes.Decode.Decoder a
decodeMagic magic decoder =
    Bytes.Decode.string (String.length magic)
        |> Bytes.Decode.andThen
            (\found ->
                if found == magic then
                    decoder

                else
                    Bytes.Decode.fail
            )


decodeRepeat : Int -> Bytes.Decode.Decoder a -> Bytes.Decode.Decoder (List a)
decodeRepeat count decoder =
    Bytes.Decode.loop ( count, [] )
        (\( left, acc ) ->
            if left <= 0 then
                Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse acc))

            else
                Bytes.Decode.map (\x -> Bytes.Decode.Loop ( left - 1, x :: acc )) decoder
        )



-- TIMING


{-| What all the tracks say, each at its time in milliseconds, in order. Nothing if it isn't a MIDI file.
-}
timedEvents : Bytes -> Maybe (List ( Float, Event ))
timedEvents data =
    Bytes.Decode.decode decodeFile data
        |> Maybe.map
            (\( header, tracks ) ->
                let
                    all : List ( Int, Event )
                    all =
                        List.concat tracks |> List.sortBy Tuple.first
                in
                List.map (Tuple.mapFirst (tickToMs header.division (List.filterMap tempoChange all))) all
            )


{-| The tracks' notes, in milliseconds. Every track plays at once, with the tempo
changes of all of them (in a format 1 file, the first track has them).
-}
toSong : Header -> List (List ( Int, Event )) -> Song
toSong header tracks =
    let
        msAt : Int -> Int
        msAt tick =
            round (msAtTick tick)

        msAtTick : Int -> Float
        msAtTick =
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

        Control _ _ _ ->
            Nothing

        Program _ _ ->
            Nothing

        PitchBend _ _ ->
            Nothing

        Other ->
            Nothing


{-| Ticks into milliseconds, given the tempo changes (tick, microseconds a beat) in
order. The division is ticks a beat, or with its top bit set, SMPTE frames a second
and ticks a frame, which no tempo changes.
-}
tickToMs : Int -> List ( Int, Int ) -> Int -> Float
tickToMs division tempos =
    if division >= 0x8000 then
        let
            framesPerSecond =
                256 - Bitwise.shiftRightBy 8 division

            ticksPerFrame =
                max 1 (Bitwise.and 0xFF division)
        in
        \tick -> toFloat tick * 1000 / toFloat (framesPerSecond * ticksPerFrame)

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
                    segment.ms + toFloat (tick - segment.tick) * segment.msPerTick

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

                        Control _ _ _ ->
                            state

                        Program _ _ ->
                            state

                        PitchBend _ _ ->
                            state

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
