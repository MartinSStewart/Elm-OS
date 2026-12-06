module MidiViewer exposing
    ( HeldNote
    , Model
    , PlayedNote
    , devicesChanged
    , init
    , limits
    , onClick
    , received
    , testFact
    , view
    )

{-| The MIDI app: what is being played on a piano keyboard plugged in by USB, live. An
Elm OS take on github.com/MartinSStewart/midi-viewer's piano roll: its notes coloured by
channel and see-through by velocity, its key lanes and the keys lighting up while they
sound, with notes coming in as they are played rather than from a file.

The keyboard lies along the bottom, so its keys are where the real keyboard's are; each
note grows up out of its key while the key is down, then rises away as time goes on.

The host (host/init/src/midi.rs) sends the keyboard's bytes as they come
(`received`), with the time it read them; `Midi.feed` puts them together into
messages. Only the last `keepFor` of notes is kept.

-}

import App
import Bytes exposing (Bytes)
import Bytes.Decode as BD
import Color
import Coord exposing (Coord)
import Json.Encode as E
import MidiViewer.Midi as Midi exposing (Channel, MidiEvent(..), Note, Velocity)
import MidiViewer.Types exposing (Device, UiId(..))
import Sprite exposing (Triangle)
import Time
import Ui
import UiId
import Units exposing (UiPixels)


type alias Model =
    { isOpen : Bool
    , devices : List Device
    , -- Each device's messages read so far, by its id.
      parsers : List ( Int, Midi.Parser )
    , -- The keys down now.
      held : List HeldNote
    , -- The notes let go, newest first.
      played : List PlayedNote
    , -- The last message, for the line under the keyboard.
      lastEvent : Maybe MidiEvent
    , -- The last `keepBytes` bytes that came, oldest first, shown as they are under the
      -- keyboard: what a keyboard (or a USB MIDI cable) really sends.
      lastBytes : List Int
    }


type alias HeldNote =
    { device : Int
    , channel : Channel
    , note : Note
    , velocity : Velocity
    , start : Time.Posix
    }


type alias PlayedNote =
    { channel : Channel
    , note : Note
    , velocity : Velocity
    , start : Time.Posix
    , end : Time.Posix
    }


init : Model
init =
    { isOpen = False
    , devices = []
    , parsers = []
    , held = []
    , played = []
    , lastEvent = Nothing
    , lastBytes = []
    }


keepBytes : Int
keepBytes =
    24


{-| Notes that ended longer ago than this are dropped, and only the newest `keepNotes`.
-}
keepFor : Int
keepFor =
    120 * 1000


keepNotes : Int
keepNotes =
    2000


onClick : UiId -> Model -> Model
onClick id model =
    case id of
        OpenButton ->
            { model | isOpen = not model.isOpen }

        CloseButton ->
            { model | isOpen = False }

        ClearButton ->
            -- Lets go of held keys too: a key whose release got lost (a cable that
            -- garbles bytes) would otherwise stay held.
            { model | held = [], played = [], lastEvent = Nothing, lastBytes = [] }


{-| The MIDI inputs now. Keys held on one that has gone (or was opened again, which a
restart does) are let go of without a trace: when they went up is unknown.
-}
devicesChanged : List Device -> Model -> Model
devicesChanged devices model =
    let
        still id =
            List.any (\device -> device.id == id) devices
    in
    { model
        | devices = devices
        , parsers = List.filter (\( id, _ ) -> still id) model.parsers
        , held = List.filter (\held -> still held.device) model.held
    }


{-| Bytes from MIDI input `deviceId`, read at `time`.
-}
received : Int -> Time.Posix -> Bytes -> Model -> Model
received deviceId time data model =
    let
        parser =
            List.filter (\( id, _ ) -> id == deviceId) model.parsers
                |> List.head
                |> Maybe.map Tuple.second
                |> Maybe.withDefault Midi.initParser

        bytes =
            bytesToList data

        ( parsed, events ) =
            Midi.feed bytes parser

        withEvents =
            List.foldl (event deviceId time) model events
    in
    { withEvents
        | parsers = ( deviceId, parsed ) :: List.filter (\( id, _ ) -> id /= deviceId) model.parsers
        , played =
            List.filter (\note -> Time.posixToMillis note.end > Time.posixToMillis time - keepFor) withEvents.played
                |> List.take keepNotes
        , lastEvent =
            case List.reverse events of
                last :: _ ->
                    Just last

                [] ->
                    model.lastEvent
        , lastBytes =
            let
                all =
                    model.lastBytes ++ bytes
            in
            List.drop (List.length all - keepBytes) all
    }


event : Int -> Time.Posix -> MidiEvent -> Model -> Model
event deviceId time midiEvent model =
    case midiEvent of
        NoteOn channel note velocity ->
            let
                released =
                    release deviceId time channel note model
            in
            { released
                | held = released.held ++ [ { device = deviceId, channel = channel, note = note, velocity = velocity, start = time } ]
            }

        NoteOff channel note _ ->
            release deviceId time channel note model

        NoteAfterTouch _ _ _ ->
            model

        ControlChange _ _ _ ->
            model

        ProgramChange _ _ ->
            model

        ChannelAfterTouch _ _ ->
            model

        PitchBend _ _ ->
            model

        SysEx _ ->
            model


{-| The key goes up, if it was down: it becomes a played note.
-}
release : Int -> Time.Posix -> Channel -> Note -> Model -> Model
release deviceId time channel note model =
    let
        isIt held =
            held.device == deviceId && held.channel == channel && held.note == note

        ( up, stillDown ) =
            List.partition isIt model.held
    in
    { model
        | held = stillDown
        , played =
            List.map
                (\held -> { channel = held.channel, note = held.note, velocity = held.velocity, start = held.start, end = time })
                up
                ++ model.played
    }


{-| For the QEMU tests (Main.testFacts): the MIDI inputs' names, the keys down, and how
many notes have been played.
-}
testFact : Model -> E.Value
testFact model =
    E.object
        [ ( "devices", E.list (\device -> E.string device.name) model.devices )
        , ( "held", E.list (\held -> E.string (Midi.noteName held.note)) model.held )
        , ( "played", E.int (List.length model.played) )
        ]


bytesToList : Bytes -> List Int
bytesToList bytes =
    BD.decode
        (BD.loop ( Bytes.width bytes, [] )
            (\( left, soFar ) ->
                if left <= 0 then
                    BD.succeed (BD.Done (List.reverse soFar))

                else
                    BD.map (\byte -> BD.Loop ( left - 1, byte :: soFar )) BD.unsignedInt8
            )
        )
        bytes
        |> Maybe.withDefault []



-- VIEW


limits : App.Limits
limits =
    { min = Coord.xy 420 260, preferred = Coord.xy 900 520, max = Coord.xy 1600 1000 }


{-| The window, `size` big, at wall-clock time `now` (the last frame's).
-}
view : Coord UiPixels -> Maybe Time.Posix -> Model -> Ui.Element UiId.UiId
view size now model =
    App.smallWindow
        { title = "MIDI", close = UiId.MidiViewer CloseButton, size = size }
        (rows now model)


rows : Maybe Time.Posix -> Model -> Coord UiPixels -> Ui.Element UiId.UiId
rows maybeNow model size =
    let
        width =
            Coord.xRaw size

        gap =
            4

        header =
            Ui.leftAndRight (Units.ui width)
                (Ui.colorText
                    (if List.isEmpty model.devices then
                        Color.dimTextColor

                     else
                        Color.successColor
                    )
                    (devicesText model.devices)
                )
                (Ui.button { id = UiId.MidiViewer ClearButton, pad = Ui.paddingXY 6 3 } (Ui.text "Clear"))

        footer =
            Ui.column 2
                [ Ui.text (heldText model.held)
                , Ui.colorText Color.dimTextColor
                    (case model.lastEvent of
                        Just last ->
                            Midi.eventToString last

                        Nothing ->
                            " "
                    )
                , Ui.monoColorText Color.dimTextColor
                    (case model.lastBytes of
                        [] ->
                            " "

                        _ ->
                            "Bytes: " ++ String.join " " (List.map hex model.lastBytes)
                    )
                ]

        rollSize =
            Coord.xy width (Coord.yRaw size - Coord.yRaw (Ui.size header) - Coord.yRaw (Ui.size footer) - 2 * gap |> max 40)

        -- Before the first frame, the newest note's time.
        now =
            case maybeNow of
                Just time ->
                    Time.posixToMillis time

                Nothing ->
                    List.map (\held -> Time.posixToMillis held.start) model.held
                        ++ List.map (\note -> Time.posixToMillis note.end) model.played
                        |> List.maximum
                        |> Maybe.withDefault 0
    in
    Ui.column gap
        [ header
        , Ui.quads { size = rollSize, triangles = pianoRoll now rollSize model }
        , footer
        ]


hex : Int -> String
hex byte =
    String.slice (byte // 16) (byte // 16 + 1) "0123456789ABCDEF" ++ String.slice (modBy 16 byte) (modBy 16 byte + 1) "0123456789ABCDEF"


devicesText : List Device -> String
devicesText devices =
    case devices of
        [] ->
            "No MIDI keyboard. Plug one in by USB."

        _ ->
            String.join ", " (List.map .name devices) ++ " connected"


heldText : List HeldNote -> String
heldText held =
    case held of
        [] ->
            "Play something!"

        _ ->
            "Playing "
                ++ (List.map .note held
                        |> List.sort
                        |> List.map Midi.noteName
                        |> String.join " "
                   )



-- THE PIANO ROLL


{-| A piano's 88 keys: A0 to C8.
-}
lowest : Note
lowest =
    21


highest : Note
highest =
    108


whiteKeys : Int
whiteKeys =
    52


{-| How far notes rise in a second, in UI pixels.
-}
pixelsPerSecond : Float
pixelsPerSecond =
    100


{-| The white keys below `note` from C-1 (note 0).
-}
whiteIndex : Note -> Int
whiteIndex note =
    let
        inOctave =
            case modBy 12 note of
                0 ->
                    0

                1 ->
                    1

                2 ->
                    1

                3 ->
                    2

                4 ->
                    2

                5 ->
                    3

                6 ->
                    4

                7 ->
                    4

                8 ->
                    5

                9 ->
                    5

                10 ->
                    6

                _ ->
                    6
    in
    (note // 12) * 7 + inOctave


type alias Layout =
    { left : Float
    , whiteWidth : Float
    , blackWidth : Float
    , rollHeight : Float
    , keysHeight : Float
    }


layout : Coord UiPixels -> Layout
layout size =
    let
        whiteWidth =
            toFloat (max 4 (Coord.xRaw size // whiteKeys))

        height =
            toFloat (Coord.yRaw size)

        keysHeight =
            clamp 24 (height * 0.3) (whiteWidth * 6)
    in
    { left = toFloat (floor ((toFloat (Coord.xRaw size) - whiteWidth * toFloat whiteKeys) / 2))
    , whiteWidth = whiteWidth
    , blackWidth = toFloat (round (whiteWidth * 0.6))
    , rollHeight = height - keysHeight
    , keysHeight = keysHeight
    }


{-| Where a key's lane starts, and how wide it is.
-}
lane : Layout -> Note -> ( Float, Float )
lane l note =
    let
        white =
            toFloat (whiteIndex note - whiteIndex lowest)
    in
    if Midi.isBlackKey note then
        ( l.left + (white + 1) * l.whiteWidth - l.blackWidth / 2, l.blackWidth )

    else
        ( l.left + white * l.whiteWidth, l.whiteWidth )


pianoRoll : Int -> Coord UiPixels -> Model -> List (Triangle UiPixels)
pianoRoll now size model =
    let
        l =
            layout size

        -- The roll is as wide as the keyboard.
        width =
            l.whiteWidth * toFloat whiteKeys

        notes =
            List.range lowest highest

        ( whites, blacks ) =
            List.partition (\note -> not (Midi.isBlackKey note)) notes

        -- The keys sounding now: their channel's colour.
        heldOn note =
            List.filter (\held -> held.note == note) model.held |> List.head

        y : Int -> Float
        y time =
            l.rollHeight - toFloat (now - time) * pixelsPerSecond / 1000

        background =
            rect (Color.midiRollColor { blackLane = False, line = False }) l.left 0 width l.rollHeight
                ++ List.concatMap
                    (\note ->
                        let
                            ( x, w ) =
                                lane l note
                        in
                        rect (Color.midiRollColor { blackLane = True, line = False }) x 0 w l.rollHeight
                    )
                    blacks
                -- Between octaves (B and C) and between E and F, where white keys meet
                -- with no black key between them.
                ++ List.concatMap
                    (\note ->
                        if modBy 12 note == 0 || modBy 12 note == 5 then
                            rect (Color.midiRollColor { blackLane = False, line = True }) (Tuple.first (lane l note)) 0 1 l.rollHeight

                        else
                            []
                    )
                    whites

        -- A line for each second, going up with the notes.
        seconds =
            List.range 0 (ceiling (l.rollHeight / pixelsPerSecond))
                |> List.concatMap
                    (\ago ->
                        let
                            lineY =
                                y ((now // 1000 - ago) * 1000)
                        in
                        if lineY >= 0 && lineY < l.rollHeight then
                            rect (Color.midiRollColor { blackLane = False, line = True }) l.left lineY width 1

                        else
                            []
                    )

        noteRect : { a | channel : Channel, note : Note, velocity : Velocity } -> Int -> Int -> List (Triangle UiPixels)
        noteRect note start end =
            let
                ( x, w ) =
                    lane l note.note

                top =
                    max 0 (y start)

                bottom =
                    min l.rollHeight (y end)
            in
            if note.note < lowest || note.note > highest || bottom <= 0 then
                []

            else
                rect
                    (Color.midiChannelColor { channel = note.channel, blackKey = Midi.isBlackKey note.note, velocity = note.velocity })
                    (x + 1)
                    top
                    (w - 2)
                    (max 2 (bottom - top))

        -- White notes first, so the black keys' notes are on top where lanes overlap.
        byKey list =
            let
                ( black, white ) =
                    List.partition (\note -> Midi.isBlackKey note.note) list
            in
            white ++ black

        playedNotes =
            List.concatMap (\note -> noteRect note (Time.posixToMillis note.start) (Time.posixToMillis note.end)) (byKey model.played)

        heldNotes =
            List.concatMap (\note -> noteRect note (Time.posixToMillis note.start) now) (byKey model.held)

        keyColor note =
            case heldOn note of
                Just held ->
                    Color.midiChannelColor { channel = held.channel, blackKey = Midi.isBlackKey note, velocity = 127 }

                Nothing ->
                    Color.midiKeyColor (not (Midi.isBlackKey note))

        keys =
            rect (Color.midiKeyColor False) l.left l.rollHeight width l.keysHeight
                ++ List.concatMap
                    (\note ->
                        let
                            ( x, w ) =
                                lane l note
                        in
                        rect (keyColor note) x (l.rollHeight + 1) (w - 1) (l.keysHeight - 1)
                    )
                    whites
                ++ List.concatMap
                    (\note ->
                        let
                            ( x, w ) =
                                lane l note
                        in
                        rect (keyColor note) x l.rollHeight w (l.keysHeight * 0.62)
                    )
                    blacks
    in
    background ++ seconds ++ playedNotes ++ heldNotes ++ keys


rect : Color.Color -> Float -> Float -> Float -> Float -> List (Triangle UiPixels)
rect color x y w h =
    [ Sprite.triangle color ( x, y ) ( x + w, y ) ( x + w, y + h )
    , Sprite.triangle color ( x, y ) ( x + w, y + h ) ( x, y + h )
    ]
