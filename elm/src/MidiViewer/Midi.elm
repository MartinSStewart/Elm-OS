module MidiViewer.Midi exposing
    ( Channel
    , MidiEvent(..)
    , Note
    , Parser
    , Velocity
    , eventToString
    , feed
    , initParser
    , isBlackKey
    , noteName
    )

{-| MIDI as a keyboard sends it, live: the channel messages of
github.com/MartinSStewart/midi-viewer's Midi.elm (its types, names and event text), read
from a stream of bytes rather than from a file.

A raw MIDI device (host/init/src/midi.rs) gives bytes as they come, so a message can be
split between two reads, and keyboards leave out a message's status byte when it is the
same as the last one's ("running status": a chord is one note-on status and then pairs
of note and velocity). `Parser` keeps what it needs between reads.

-}

import Bitwise


type alias Channel =
    Int


type alias Note =
    Int


type alias Velocity =
    Int


{-| A channel message, as midi-viewer's MidiEvent has them, plus a SysEx's bytes. A
note-on with velocity 0 is a note-off, as the MIDI standard says.
-}
type MidiEvent
    = NoteOn Channel Note Velocity
    | NoteOff Channel Note Velocity
    | NoteAfterTouch Channel Note Velocity
    | ControlChange Channel Int Int
    | ProgramChange Channel Int
    | ChannelAfterTouch Channel Velocity
    | PitchBend Channel Int
    | SysEx (List Int)


{-| `status` is the running status (a channel message's status byte), `data` the data
bytes of the message being read so far (newest first), `sysEx` the bytes of a SysEx
being read (newest first), and `maybeData` a byte that is either a status byte or a
broken last data byte (see `step`).
-}
type alias Parser =
    { status : Maybe Int
    , data : List Int
    , sysEx : Maybe (List Int)
    , maybeData : Maybe Int
    }


initParser : Parser
initParser =
    { status = Nothing, data = [], sysEx = Nothing, maybeData = Nothing }


{-| Read some more bytes: the events they finish, oldest first.
-}
feed : List Int -> Parser -> ( Parser, List MidiEvent )
feed bytes parser =
    let
        ( parsed, events ) =
            List.foldl step ( parser, [] ) bytes
                -- What came was a whole message (a USB MIDI cable sends whole ones): a
                -- byte still in doubt ended it.
                |> resolveAsData
    in
    ( parsed, List.reverse events )


{-| Some cheap USB MIDI cables ("USB2.0-MIDI", QinHeng's CH345) now and then send a key's
release as 90 40 80 rather than 90 40 00: the last data byte with its top bit set, which
reads as a note-off's status byte, so the key would stay held. A status byte can't
really come where a message's last data byte is due (it would cut the message off), so
such a byte waits in `maybeData`: if data bytes follow, it was a status byte; if a status
byte follows, or nothing more came in this read, it was the data byte, top bit cleared.
-}
step : Int -> ( Parser, List MidiEvent ) -> ( Parser, List MidiEvent )
step byte ( parser, events ) =
    case parser.maybeData of
        Just doubtful ->
            if byte >= 0xF8 then
                ( parser, events )

            else if byte < 0x80 then
                stepByte byte (stepByte doubtful ( { parser | maybeData = Nothing }, events ))

            else
                stepByte byte (resolveAsData ( parser, events ))

        Nothing ->
            if byte >= 0x80 && byte < 0xF0 && parser.sysEx == Nothing && lastDataDue parser then
                ( { parser | maybeData = Just byte }, events )

            else
                stepByte byte ( parser, events )


{-| A two data byte message has its first data byte and waits for its last.
-}
lastDataDue : Parser -> Bool
lastDataDue parser =
    case parser.status of
        Just status ->
            dataLength status == 2 && List.length parser.data == 1

        Nothing ->
            False


resolveAsData : ( Parser, List MidiEvent ) -> ( Parser, List MidiEvent )
resolveAsData ( parser, events ) =
    case parser.maybeData of
        Just doubtful ->
            stepByte (Bitwise.and 0x7F doubtful) ( { parser | maybeData = Nothing }, events )

        Nothing ->
            ( parser, events )


stepByte : Int -> ( Parser, List MidiEvent ) -> ( Parser, List MidiEvent )
stepByte byte ( parser, events ) =
    if byte >= 0xF8 then
        -- Real time (a clock, active sensing): can come anywhere, changes nothing.
        ( parser, events )

    else if byte == 0xF0 then
        ( { parser | status = Nothing, data = [], sysEx = Just [] }, events )

    else if byte == 0xF7 then
        case parser.sysEx of
            Just sysEx ->
                ( { parser | sysEx = Nothing }, SysEx (List.reverse sysEx) :: events )

            Nothing ->
                ( parser, events )

    else if byte >= 0xF0 then
        -- System common (song position, tune request...): not kept as running status.
        -- Its data bytes have no status to go with, so they are skipped.
        ( { parser | status = Nothing, data = [], sysEx = Nothing }, events )

    else if byte >= 0x80 then
        ( { parser | status = Just byte, data = [], sysEx = Nothing }, events )

    else
        case parser.sysEx of
            Just sysEx ->
                ( { parser | sysEx = Just (byte :: sysEx) }, events )

            Nothing ->
                case parser.status of
                    Just status ->
                        let
                            data =
                                byte :: parser.data
                        in
                        if List.length data >= dataLength status then
                            ( { parser | data = [] }, channelEvent status (List.reverse data) :: events )

                        else
                            ( { parser | data = data }, events )

                    Nothing ->
                        ( parser, events )


{-| How many data bytes a channel message has.
-}
dataLength : Int -> Int
dataLength status =
    case Bitwise.shiftRightBy 4 status of
        0x0C ->
            1

        0x0D ->
            1

        _ ->
            2


channelEvent : Int -> List Int -> MidiEvent
channelEvent status data =
    let
        channel =
            Bitwise.and 0x0F status

        first =
            List.head data |> Maybe.withDefault 0

        second =
            List.drop 1 data |> List.head |> Maybe.withDefault 0
    in
    case Bitwise.shiftRightBy 4 status of
        0x08 ->
            NoteOff channel first second

        0x09 ->
            if second == 0 then
                NoteOff channel first 0

            else
                NoteOn channel first second

        0x0A ->
            NoteAfterTouch channel first second

        0x0B ->
            ControlChange channel first second

        0x0C ->
            ProgramChange channel first

        0x0D ->
            ChannelAfterTouch channel first

        _ ->
            PitchBend channel (first + second * 128 - 8192)


{-| "C4" is middle C (note 60), as midi-viewer names them.
-}
noteName : Note -> String
noteName note =
    let
        names =
            [ "C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B" ]

        name =
            List.drop (modBy 12 note) names
                |> List.head
                |> Maybe.withDefault "?"
    in
    name ++ String.fromInt (note // 12 - 1)


isBlackKey : Note -> Bool
isBlackKey note =
    List.member (modBy 12 note) [ 1, 3, 6, 8, 10 ]


{-| As midi-viewer's event list writes them, channels counted from 1.
-}
eventToString : MidiEvent -> String
eventToString event =
    let
        ch channel =
            "channel " ++ String.fromInt (channel + 1)
    in
    case event of
        NoteOn channel note velocity ->
            "Note on " ++ noteName note ++ ", velocity " ++ String.fromInt velocity ++ ", " ++ ch channel

        NoteOff channel note _ ->
            "Note off " ++ noteName note ++ ", " ++ ch channel

        NoteAfterTouch channel note pressure ->
            "Aftertouch " ++ noteName note ++ ", " ++ String.fromInt pressure ++ ", " ++ ch channel

        ControlChange channel controller value ->
            controllerName controller ++ " " ++ String.fromInt value ++ ", " ++ ch channel

        ProgramChange channel program ->
            "Program change " ++ String.fromInt (program + 1) ++ ", " ++ ch channel

        ChannelAfterTouch channel pressure ->
            "Channel aftertouch " ++ String.fromInt pressure ++ ", " ++ ch channel

        PitchBend channel bend ->
            "Pitch bend " ++ String.fromInt bend ++ ", " ++ ch channel

        SysEx bytes ->
            "SysEx, " ++ String.fromInt (List.length bytes) ++ " bytes"


controllerName : Int -> String
controllerName controller =
    case controller of
        1 ->
            "Modulation"

        7 ->
            "Volume"

        10 ->
            "Pan"

        11 ->
            "Expression"

        64 ->
            "Sustain pedal"

        66 ->
            "Sostenuto pedal"

        67 ->
            "Soft pedal"

        _ ->
            "Control " ++ String.fromInt controller
