module ElmDoom.Audio.Music exposing
    ( Info, toFile, isSong, info
    , sampleRate, samplesPerBlock, Decoder, startAt, next
    , volumeOf
    )

{-| Doom's music: notes (a MUS lump, ElmDoom.Audio.Mus, or a MIDI file, as Freedoom has) and the instruments to play them with (the
WAD's GENMIDI lump), played on the chip in ElmDoom.Audio.Opl.

What a note does to the chip is as in Chocolate Doom's i\_oplmusic.c, by Simon Howard
(GPL-2.0-or-later), which does what DOS Doom v1.9's sound library does, also where that is odd: which
notes stop when there are more than the chip has voices for, and the frequency table.

The song is worked out as it is played, a block at a time, like the other sound files (AudioFile.elm).


# Songs

@docs Info, toFile, isSong, info


# Playing

@docs sampleRate, samplesPerBlock, Decoder, startAt, next


# How loud

@docs volumeOf

-}

import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import ElmDoom.Audio.Mus
import ElmDoom.Audio.Opl
import FlatArray exposing (FlatArray)
import MidiViewer.MidiFile


{-| How long a song is, in samples.
-}
type alias Info =
    { samples : Int }


{-| A song as one file: the instruments, then the notes.
-}
toFile : { instruments : Bytes, notes : Bytes } -> Bytes
toFile { instruments, notes } =
    Bytes.Encode.encode
        (Bytes.Encode.sequence
            [ Bytes.Encode.string magic
            , Bytes.Encode.unsignedInt32 Bytes.LE (Bytes.width instruments)
            , Bytes.Encode.bytes instruments
            , Bytes.Encode.bytes notes
            ]
        )


magic : String
magic =
    "DOOMSONG"


{-| Whether these are the first bytes (12 are enough) of what `toFile` makes.
-}
isSong : Bytes -> Bool
isSong bytes =
    Bytes.Decode.decode (Bytes.Decode.string (String.length magic)) bytes == Just magic


info : Bytes -> Result String Info
info bytes =
    case read bytes of
        Just song ->
            Ok { samples = endOf song }

        Nothing ->
            Err "it isn't a song of Doom's"


{-| `player` is what it starts with.
-}
type alias Song =
    { events : List Timed, instruments : FlatArray Instrument, player : Player }


{-| An event and the sample it is at.
-}
type alias Timed =
    { at : Int, event : ElmDoom.Audio.Mus.Event }


read : Bytes -> Maybe Song
read bytes =
    Bytes.Decode.decode
        (Bytes.Decode.map2 Tuple.pair (Bytes.Decode.string (String.length magic)) (Bytes.Decode.unsignedInt32 Bytes.LE)
            |> Bytes.Decode.andThen
                (\( _, width ) ->
                    Bytes.Decode.map2 Tuple.pair
                        (Bytes.Decode.bytes width)
                        (Bytes.Decode.bytes (max 0 (Bytes.width bytes - String.length magic - 4 - width)))
                )
        )
        bytes
        |> Maybe.andThen
            (\( instruments, notes ) ->
                Maybe.map2 (\found song -> { events = song.events, instruments = found, player = song.player })
                    (Bytes.Decode.decode decodeInstruments instruments)
                    (if Bytes.Decode.decode (Bytes.Decode.string 4) notes == Just "MThd" then
                        MidiViewer.MidiFile.timedEvents notes |> Maybe.map fromMidi

                     else
                        ElmDoom.Audio.Mus.decode notes
                            |> Maybe.map (\{ events } -> { events = timed 0 events [], player = newPlayer })
                    )
            )


{-| The events with the samples they are at, the first one at a tick.
-}
timed : Int -> List ElmDoom.Audio.Mus.Timed -> List Timed -> List Timed
timed tick events done =
    case events of
        { event, delay } :: rest ->
            timed (tick + delay) rest ({ at = samplesAt tick, event = event } :: done)

        [] ->
            -- The wait after the last event is part of the song.
            List.reverse ({ at = samplesAt tick, event = ElmDoom.Audio.Mus.ScoreEnd } :: done)


{-| A MIDI file's, as Freedoom has them. Its channels have their own numbers from the start.
-}
fromMidi : List ( Float, MidiViewer.MidiFile.Event ) -> { events : List Timed, player : Player }
fromMidi events =
    { events =
        List.filterMap
            (\( time, event ) ->
                midiEvent event
                    |> Maybe.map (\found -> { at = floor (time * toFloat sampleRate / 1000), event = found })
            )
            events
    , player = { newPlayer | numbers = List.range 0 14 |> List.map (\number -> ( number, number )) |> Dict.fromList }
    }


midiEvent : MidiViewer.MidiFile.Event -> Maybe ElmDoom.Audio.Mus.Event
midiEvent event =
    let
        -- MIDI's drums are on 9.
        channelOf : Int -> Int
        channelOf channel =
            if channel == 9 then
                drumChannel

            else if channel == drumChannel then
                9

            else
                channel
    in
    case event of
        MidiViewer.MidiFile.On channel key volume ->
            Just (ElmDoom.Audio.Mus.PlayNote (channelOf channel) key (Just volume))

        MidiViewer.MidiFile.Off channel key ->
            Just (ElmDoom.Audio.Mus.ReleaseNote (channelOf channel) key)

        MidiViewer.MidiFile.Control channel 7 value ->
            Just (ElmDoom.Audio.Mus.Controller (channelOf channel) ElmDoom.Audio.Mus.Volume value)

        MidiViewer.MidiFile.Control channel 123 _ ->
            Just (ElmDoom.Audio.Mus.System (channelOf channel) ElmDoom.Audio.Mus.AllNotesOff)

        MidiViewer.MidiFile.Control _ _ _ ->
            Nothing

        MidiViewer.MidiFile.Program channel instrument ->
            Just (ElmDoom.Audio.Mus.Controller (channelOf channel) ElmDoom.Audio.Mus.ChangeInstrument instrument)

        MidiViewer.MidiFile.PitchBend channel bend ->
            Just (ElmDoom.Audio.Mus.PitchBend (channelOf channel) (bend // 64))

        MidiViewer.MidiFile.Tempo _ ->
            Nothing

        MidiViewer.MidiFile.Other ->
            -- The end of a track, which can be a while after its last note.
            Just ElmDoom.Audio.Mus.MeasureEnd


{-| How many samples it has.
-}
endOf : Song -> Int
endOf song =
    List.foldl (\{ at } _ -> at) 0 song.events + pauseAfter



-- INSTRUMENTS


{-| `index` is from 0 to 127 for instruments, and 47 more are drums.
-}
type alias Instrument =
    { index : Int
    , flags : Int
    , fineTuning : Int
    , fixedNote : Int
    , first : InstrumentVoice
    , second : InstrumentVoice
    }


type alias InstrumentVoice =
    { modulator : ElmDoom.Audio.Opl.Registers
    , -- The modulator's level, apart from the key scaling that is also in its register
      modulatorLevel : Int
    , feedback : Int
    , carrier : ElmDoom.Audio.Opl.Registers
    , noteOffset : Int
    }


hasFixedNote : Instrument -> Bool
hasFixedNote instrument =
    Bitwise.and 1 instrument.flags /= 0


hasTwoVoices : Instrument -> Bool
hasTwoVoices instrument =
    Bitwise.and 4 instrument.flags /= 0


instrumentCount : Int
instrumentCount =
    175


drumsFrom : Int
drumsFrom =
    128


decodeInstruments : Bytes.Decode.Decoder (FlatArray Instrument)
decodeInstruments =
    Bytes.Decode.string 8
        |> Bytes.Decode.andThen
            (\start ->
                if start == "#OPL_II#" then
                    Bytes.Decode.loop ( 0, [] )
                        (\( index, done ) ->
                            if index >= instrumentCount then
                                Bytes.Decode.succeed (Bytes.Decode.Done (FlatArray.fromList (List.reverse done)))

                            else
                                Bytes.Decode.map
                                    (\instrument -> Bytes.Decode.Loop ( index + 1, instrument :: done ))
                                    (decodeInstrument index)
                        )

                else
                    Bytes.Decode.fail
            )


decodeInstrument : Int -> Bytes.Decode.Decoder Instrument
decodeInstrument index =
    Bytes.Decode.map5 (Instrument index)
        (Bytes.Decode.unsignedInt16 Bytes.LE)
        Bytes.Decode.unsignedInt8
        Bytes.Decode.unsignedInt8
        decodeInstrumentVoice
        decodeInstrumentVoice


decodeInstrumentVoice : Bytes.Decode.Decoder InstrumentVoice
decodeInstrumentVoice =
    Bytes.Decode.map5
        (\( modulator, modulatorLevel ) feedback ( carrier, _ ) _ noteOffset ->
            { modulator =
                if Bitwise.and 1 feedback == 0 then
                    { modulator | level = modulator.level + modulatorLevel }

                else
                    -- It is heard, so it starts silent like the carrier.
                    { modulator | level = modulator.level + 0x3F }
            , modulatorLevel = modulatorLevel
            , feedback = feedback
            , carrier = { carrier | level = carrier.level + 0x3F }
            , noteOffset = noteOffset
            }
        )
        decodeOperator
        Bytes.Decode.unsignedInt8
        decodeOperator
        Bytes.Decode.unsignedInt8
        (Bytes.Decode.signedInt16 Bytes.LE)


{-| Its registers, without the level, and the level.
-}
decodeOperator : Bytes.Decode.Decoder ( ElmDoom.Audio.Opl.Registers, Int )
decodeOperator =
    Bytes.Decode.map5
        (\tremolo attack sustain waveform ( scale, level ) ->
            ( { tremolo = tremolo
              , attack = attack
              , sustain = sustain
              , waveform = waveform
              , level = Bitwise.and 0xC0 scale
              }
            , Bitwise.and 0x3F level
            )
        )
        Bytes.Decode.unsignedInt8
        Bytes.Decode.unsignedInt8
        Bytes.Decode.unsignedInt8
        Bytes.Decode.unsignedInt8
        (Bytes.Decode.map2 Tuple.pair Bytes.Decode.unsignedInt8 Bytes.Decode.unsignedInt8)



-- VOLUME


{-| Songs are played at the volume Doom starts with (its menu's 8 of 15).
-}
songVolume : Int
songVolume =
    64


{-| What to scale a song's sound by for a volume from 0 to 127. The original turns each note down as it
sends it to the chip, whose steps are of 3/4 dB.
-}
volumeOf : Int -> Float
volumeOf volume =
    if volume <= 0 then
        0

    else
        10 ^ (0.75 * toFloat (levelOf 127 (min 127 volume) - levelOf 127 songVolume) / 20)


{-| How loud a note is, from 0 to 63.
-}
levelOf : Int -> Int -> Int
levelOf note channel =
    (volumeStep note * 2 * (volumeStep channel + 1)) // 512


volumeStep : Int -> Int
volumeStep volume =
    FlatArray.get volume volumeSteps |> Maybe.withDefault 127


volumeSteps : FlatArray Int
volumeSteps =
    fromHex 2
        ("0001030506080a0b0d0e101113141617191a1b1d1e202122242527292b2d2f3132343637393b3c3d3f40424344454748494a4b4c4d4f505152535454"
            ++ "55565758595a5b5c5c5d5e5f6060616263636465656667676869696a6b6b6c6d6d6e6e6f707071717272737374757576767777787879797a7a7b7b7b"
            ++ "7c7c7d7d7e7e7f7f"
        )


{-| The chip's frequency number for each 32nd of a semitone.
-}
frequencies : FlatArray Int
frequencies =
    fromHex 3
        ("13313313413413513613613713713813813913913a13b13b13c13c13d13d13e13f13f140140141142142143143144144145146146147147148149149"
            ++ "14a14a14b14c14c14d14d14e14f14f15015015115215215315315415515515615715715815815915a15a15b15b15c15d15d15e15f15f160161161162"
            ++ "16216316416416516616616716816816916a16a16b16c16c16d16e16e16f17017017117217217317417417517617617717817817917a17a17b17c17c"
            ++ "17d17e17e17f18018118118218318318418518518618718818818918a18a18b18c18d18d18e18f18f190191192192193194194195196197197198199"
            ++ "19a19a19b19c19d19d19e19f1a01a01a11a21a31a31a41a51a61a61a71a81a91a91aa1ab1ac1ad1ad1ae1af1b01b01b11b21b31b41b41b51b61b71b8"
            ++ "1b81b91ba1bb1bc1bc1bd1be1bf1c01c01c11c21c31c41c41c51c61c71c81c91c91ca1cb1cc1cd1ce1ce1cf1d01d11d21d31d31d41d51d61d71d81d8"
            ++ "1d91da1db1dc1dd1de1de1df1e01e11e21e31e41e51e51e61e71e81e91ea1eb1ec1ed1ed1ee1ef1f01f11f21f31f41f51f61f61f71f81f91fa1fb1fc"
            ++ "1fd1fe1ff20020120120220320420520620720820920a20b20c20d20e20f21021021121221321421521621721821921a21b21c21d21e21f220221222"
            ++ "22322422522622722822922a22b22c22d22e22f23023123223323423523623723823923a23b23c23d23e23f24024124224424524624724824924a24b"
            ++ "24c24d24e24f25025125225325425625725825925a25b25c25d25e25f26026226326426526626726826926a26c26d26e26f270271272273275276277"
            ++ "27827927a27b27d27e27f28028128228428528628728828928b28c28d28e28f29029229329429529629829929a29b29c29e29f2a02a12a22a42a52a6"
            ++ "2a72a92aa2ab2ac2ae2af2b02b12b22b42b52b62b72b92ba2bb2bd2be2bf2c02c22c32c42c52c72c82c92cb2cc2cd2ce2d02d12d22d42d52d62d82d9"
            ++ "2da2dc2dd2de2e02e12e22e42e52e62e82e92ea2ec2ed2ee2f02f12f22f42f52f62f82f92fb2fc2fd2ff30030230330430630730930a30b30d30e310"
            ++ "31131231431531731831a31b31c31e31f32132232432532732832932b32c32e32f33133233433533733833a33b33d33e34034134334434634734934a"
            ++ "34c34d34f35035235335535735835a35b35d35e36036136336536636836936b36c36e37037137337437637837937b37c37e380381383384386388389"
            ++ "38b38d38e39039239339539739839a39c39d39f3a13a23a43a63a73a93ab3ac3ae3b03b13b33b53b73b83ba3bc3bd3bf3c13c33c43c63c83ca3cb3cd"
            ++ "3cf3d13d23d43d63d83da3db3dd3df3e13e33e43e63e83ea3ec3ed3ef3f13f33f53f63f83fa3fc3fe36c"
        )


{-| Numbers of this many hexadecimal digits each.
-}
fromHex : Int -> String -> FlatArray Int
fromHex digits text =
    String.foldl
        (\char ( left, number, done ) ->
            let
                code : Int
                code =
                    Char.toCode char

                with : Int
                with =
                    16
                        * number
                        + (if code >= 97 then
                            code - 87

                           else
                            code - 48
                          )
            in
            if left <= 1 then
                ( digits, 0, with :: done )

            else
                ( left - 1, with, done )
        )
        ( digits, 0, [] )
        text
        |> (\( _, _, done ) -> FlatArray.fromList (List.reverse done))



-- NOTES


{-| Everything but the song: what is on each of its channels, and on each of the chip's voices.
-}
type alias Player =
    { -- By the number a channel has, which is by when it was first used
      channels : Dict Int Channel
    , -- What the song calls them
      numbers : Dict Int Int
    , free : List Voice
    , -- Those with a note, the oldest first
      playing : List Playing
    }


type alias Channel =
    { instrument : Int, volume : Int, bend : Int, noteVolume : Int }


{-| One of the chip's voices, and what it was told. Its instrument stays there when its note ends.
-}
type alias Voice =
    { chip : ElmDoom.Audio.Opl.Voice
    , instrument : Maybe ( Int, Bool )
    , carrierLevel : Int
    , modulatorLevel : Int
    }


type alias Playing =
    { voice : Voice
    , channel : Int
    , key : Int
    , note : Int
    , volume : Int
    , instrument : Instrument
    , isSecond : Bool
    , frequency : Int
    }


voiceCount : Int
voiceCount =
    9


newPlayer : Player
newPlayer =
    { channels = Dict.empty
    , numbers = Dict.empty
    , free =
        List.repeat
            voiceCount
            { chip = ElmDoom.Audio.Opl.init, instrument = Nothing, carrierLevel = 0, modulatorLevel = 0 }
    , playing = []
    }


newChannel : Channel
newChannel =
    { instrument = 0, volume = songVolume, bend = 0, noteVolume = 127 }


{-| The drums' channel, in the song and here.
-}
drumChannel : Int
drumChannel =
    15


{-| The number of a song's channel. They go up in the order they are first used, and
when too many notes sound at once those of the highest go first. The last is 9 as
the converter to MIDI that Chocolate Doom uses has the drums there.
-}
numberOf : Int -> Player -> ( Int, Player )
numberOf songChannel player =
    if songChannel == drumChannel then
        ( drumChannel, player )

    else
        case Dict.get songChannel player.numbers of
            Just number ->
                ( number, player )

            Nothing ->
                let
                    count : Int
                    count =
                        Dict.size player.numbers

                    number : Int
                    number =
                        if count < 9 then
                            count

                        else if count < 14 then
                            count + 1

                        else
                            9
                in
                ( number, { player | numbers = Dict.insert songChannel number player.numbers } )


channelAt : Int -> Player -> Channel
channelAt number player =
    Dict.get number player.channels |> Maybe.withDefault newChannel


setChannel : Int -> Channel -> Player -> Player
setChannel number channel player =
    { player | channels = Dict.insert number channel player.channels }


play : FlatArray Instrument -> ElmDoom.Audio.Mus.Event -> Player -> Player
play instruments event before =
    case event of
        ElmDoom.Audio.Mus.ReleaseNote songChannel key ->
            let
                ( number, player ) =
                    numberOf songChannel before
            in
            releaseWhere (\playing -> playing.channel == number && playing.key == key) player

        ElmDoom.Audio.Mus.PlayNote songChannel key maybeVolume ->
            let
                ( number, player ) =
                    numberOf songChannel before

                channel : Channel
                channel =
                    channelAt number player

                volume : Int
                volume =
                    Maybe.withDefault channel.noteVolume maybeVolume

                heard : Player
                heard =
                    setChannel number { channel | noteVolume = volume } player
            in
            if volume <= 0 then
                releaseWhere (\playing -> playing.channel == number && playing.key == key) heard

            else if songChannel /= drumChannel then
                startNote number key key volume (FlatArray.get channel.instrument instruments) heard

            else if key < 35 || key > 81 then
                heard

            else
                startNote number key 60 volume (FlatArray.get (drumsFrom + key - 35) instruments) heard

        ElmDoom.Audio.Mus.PitchBend songChannel bend ->
            let
                ( number, player ) =
                    numberOf songChannel before

                channel : Channel
                channel =
                    channelAt number player

                bent : Channel
                bent =
                    { channel | bend = bend // 2 - 64 }

                ( same, others ) =
                    List.partition (\playing -> playing.channel == number) player.playing
            in
            -- Those that are bent count as the newest from now on.
            setChannel number bent { player | playing = others ++ List.map (tune bent) same }

        ElmDoom.Audio.Mus.System songChannel system ->
            let
                ( number, player ) =
                    numberOf songChannel before
            in
            if system == ElmDoom.Audio.Mus.AllNotesOff then
                releaseWhere (\playing -> playing.channel == number) player

            else
                player

        ElmDoom.Audio.Mus.Controller songChannel controller value ->
            let
                ( number, player ) =
                    numberOf songChannel before

                channel : Channel
                channel =
                    channelAt number player
            in
            case controller of
                ElmDoom.Audio.Mus.ChangeInstrument ->
                    setChannel number { channel | instrument = value } player

                ElmDoom.Audio.Mus.Volume ->
                    let
                        louder : Channel
                        louder =
                            { channel | volume = min songVolume value }
                    in
                    setChannel number
                        louder
                        { player
                            | playing =
                                List.map
                                    (\playing ->
                                        if playing.channel == number then
                                            { playing | voice = setLevels louder.volume playing playing.voice }

                                        else
                                            playing
                                    )
                                    player.playing
                        }

                _ ->
                    -- The driver does nothing with the others, nor has the chip a left and a right.
                    player

        ElmDoom.Audio.Mus.MeasureEnd ->
            before

        ElmDoom.Audio.Mus.ScoreEnd ->
            before


releaseWhere : (Playing -> Bool) -> Player -> Player
releaseWhere isOver player =
    let
        ( over, others ) =
            List.partition isOver player.playing
    in
    { player | playing = others, free = player.free ++ List.map released over }


released : Playing -> Voice
released { voice } =
    { voice | chip = ElmDoom.Audio.Opl.keyOff voice.chip }


startNote : Int -> Int -> Int -> Int -> Maybe Instrument -> Player -> Player
startNote number key note volume maybeInstrument player =
    case maybeInstrument of
        Just instrument ->
            let
                with : Player
                with =
                    (if List.isEmpty player.free then
                        stopOne player

                     else
                        player
                    )
                        |> startVoice number key note volume instrument False
            in
            if hasTwoVoices instrument then
                -- It is left out when there is no voice left for it.
                startVoice number key note volume instrument True with

            else
                with

        Nothing ->
            player


{-| Makes room for a note: the last of the notes' second voices and those on the highest channel goes.
-}
stopOne : Player -> Player
stopOne player =
    let
        choose : Playing -> { index : Int, chosen : Int, channel : Int } -> { index : Int, chosen : Int, channel : Int }
        choose playing found =
            if playing.isSecond || playing.channel >= found.channel then
                { index = found.index + 1, chosen = found.index, channel = playing.channel }

            else
                { found | index = found.index + 1 }

        { chosen } =
            List.foldl choose
                { index = 0
                , chosen = 0
                , channel = List.head player.playing |> Maybe.map .channel |> Maybe.withDefault 0
                }
                player.playing
    in
    { player
        | playing = List.take chosen player.playing ++ List.drop (chosen + 1) player.playing
        , free = player.free ++ List.map released (List.take 1 (List.drop chosen player.playing))
    }


startVoice : Int -> Int -> Int -> Int -> Instrument -> Bool -> Player -> Player
startVoice number key note volume instrument isSecond player =
    case player.free of
        voice :: rest ->
            let
                channel : Channel
                channel =
                    channelAt number player

                part : InstrumentVoice
                part =
                    partOf instrument isSecond

                ready : Voice
                ready =
                    if voice.instrument == Just ( instrument.index, isSecond ) then
                        voice

                    else
                        { chip =
                            ElmDoom.Audio.Opl.setOperators
                                { modulator = part.modulator, carrier = part.carrier }
                                voice.chip
                                |> ElmDoom.Audio.Opl.setFeedback part.feedback
                        , instrument = Just ( instrument.index, isSecond )
                        , carrierLevel = part.carrier.level
                        , modulatorLevel = part.modulator.level
                        }

                playing : Playing
                playing =
                    { voice = ready
                    , channel = number
                    , key = key
                    , note =
                        if hasFixedNote instrument then
                            instrument.fixedNote

                        else
                            note
                    , volume = volume
                    , instrument = instrument
                    , isSecond = isSecond
                    , frequency = 0
                    }

                tuned : Playing
                tuned =
                    tune channel { playing | voice = setLevels channel.volume playing ready }

                started : Voice
                started =
                    tuned.voice
            in
            { player
                | free = rest
                , playing =
                    player.playing
                        ++ [ { tuned | voice = { started | chip = ElmDoom.Audio.Opl.keyOn started.chip } } ]
            }

        [] ->
            player


partOf : Instrument -> Bool -> InstrumentVoice
partOf instrument isSecond =
    if isSecond then
        instrument.second

    else
        instrument.first


{-| Tells the chip how loud the note is on a channel of this volume.
-}
setLevels : Int -> Playing -> Voice -> Voice
setLevels channelVolume playing voice =
    let
        part : InstrumentVoice
        part =
            partOf playing.instrument playing.isSecond

        quieter : Int
        quieter =
            0x3F - levelOf playing.volume channelVolume
    in
    if quieter == Bitwise.and 0x3F voice.carrierLevel then
        voice

    else
        let
            carrierLevel : Int
            carrierLevel =
                quieter + Bitwise.and 0xC0 voice.carrierLevel

            modulatorLevel : Int
            modulatorLevel =
                if Bitwise.and 1 part.feedback /= 0 && part.modulatorLevel /= 0x3F then
                    max part.modulatorLevel quieter + Bitwise.and 0xC0 voice.modulatorLevel

                else
                    voice.modulatorLevel
        in
        { voice
            | carrierLevel = carrierLevel
            , modulatorLevel = modulatorLevel
            , chip = ElmDoom.Audio.Opl.setLevels { modulator = modulatorLevel, carrier = carrierLevel } voice.chip
        }


{-| Tells the chip the note's frequency.
-}
tune : Channel -> Playing -> Playing
tune channel playing =
    let
        frequency : Int
        frequency =
            frequencyOf channel playing

        voice : Voice
        voice =
            playing.voice
    in
    if frequency == playing.frequency then
        playing

    else
        { playing
            | frequency = frequency
            , voice =
                { voice
                    | chip =
                        ElmDoom.Audio.Opl.setFrequency
                            { number = Bitwise.and 1023 frequency, block = Bitwise.and 7 (frequency // 1024) }
                            voice.chip
                }
        }


{-| The chip's number for it, plus 1024 times the octave.
-}
frequencyOf : Channel -> Playing -> Int
frequencyOf channel playing =
    let
        note : Int
        note =
            inRange
                (if hasFixedNote playing.instrument then
                    playing.note

                 else
                    playing.note + (partOf playing.instrument playing.isSecond).noteOffset
                )

        index : Int
        index =
            max 0
                (64
                    + 32
                    * note
                    + channel.bend
                    + (if playing.isSecond then
                        playing.instrument.fineTuning // 2 - 64

                       else
                        0
                      )
                )

        -- The first notes have numbers of their own; from there on every octave has the same ones.
        octaves : Int
        octaves =
            284
    in
    if index < octaves then
        FlatArray.get index frequencies |> Maybe.withDefault 0

    else
        (FlatArray.get (octaves + modBy 384 (index - octaves)) frequencies |> Maybe.withDefault 0)
            + 1024
            * min 7 ((index - octaves) // 384)


{-| The same note in the octaves there are, from 0 to 95.
-}
inRange : Int -> Int
inRange note =
    if note < 0 then
        modBy 12 note

    else if note > 95 then
        84 + modBy 12 note

    else
        note



-- PLAYING


sampleRate : Int
sampleRate =
    ElmDoom.Audio.Opl.sampleRate


samplesPerBlock : Int
samplesPerBlock =
    1024


{-| The first sample of a tick.
-}
samplesAt : Int -> Int
samplesAt tick =
    tick * sampleRate // ElmDoom.Audio.Mus.ticksPerSecond


{-| Between a song's end and its start again: 5 ms.
-}
pauseAfter : Int
pauseAfter =
    249


type Decoder
    = Decoder
        { instruments : FlatArray Instrument
        , events : List Timed
        , player : Player
        , -- The samples worked out so far, counted from the start of the song
          position : Int
        , end : Int
        }


{-| A decoder whose next block is this one. The notes before it are gone through without working out
their sound.
-}
startAt : Bytes -> Int -> Decoder
startAt bytes block =
    let
        position : Int
        position =
            block * samplesPerBlock

        song : Song
        song =
            read bytes |> Maybe.withDefault { events = [], instruments = FlatArray.empty, player = newPlayer }

        at : Playback
        at =
            playUntil position song.instruments { events = song.events, player = song.player }
    in
    Decoder
        { instruments = song.instruments
        , events = at.events
        , player = at.player
        , position = position
        , end = endOf song
        }


{-| The events to come, and what those before have done.
-}
type alias Playback =
    { events : List Timed, player : Player }


{-| Plays the events whose time has come at a sample.
-}
playUntil : Int -> FlatArray Instrument -> Playback -> Playback
playUntil position instruments playback =
    case playback.events of
        { at, event } :: rest ->
            if at <= position then
                playUntil position instruments { events = rest, player = play instruments event playback.player }

            else
                playback

        [] ->
            playback


{-| The next block's samples, from -1 to 1, and the decoder after it. Nothing when the song is over.
-}
next : Decoder -> Maybe ( FlatArray Float, Decoder )
next (Decoder decoder) =
    if decoder.position >= decoder.end then
        Nothing

    else
        let
            until : Int
            until =
                min decoder.end (decoder.position + samplesPerBlock)

            ( samples, at ) =
                fill until decoder.instruments decoder.position { events = decoder.events, player = decoder.player } []
        in
        Just
            ( FlatArray.fromList (toSamples samples [])
            , Decoder { decoder | events = at.events, player = at.player, position = until }
            )


{-| Samples as the chip gives them, the last first, as a sound's.
-}
toSamples : List Int -> List Float -> List Float
toSamples samples done =
    case samples of
        sample :: rest ->
            toSamples rest (clamp -1 1 (toFloat sample / 32768) :: done)

        [] ->
            done


{-| The samples from `position` up to `until`, the last first, before `done`.
-}
fill : Int -> FlatArray Instrument -> Int -> Playback -> List Int -> ( List Int, Playback )
fill until instruments position before done =
    if position >= until then
        ( done, before )

    else
        let
            at : Playback
            at =
                playUntil position instruments before

            count : Int
            count =
                max 1
                    ((case at.events of
                        following :: _ ->
                            min until following.at

                        [] ->
                            until
                     )
                        - position
                    )

            ( samples, player ) =
                render { from = position, count = count } at.player
        in
        fill until instruments (position + count) { at | player = player } (samples ++ done)


render : { from : Int, count : Int } -> Player -> ( List Int, Player )
render range player =
    let
        add : ElmDoom.Audio.Opl.Voice -> List Int -> ( List Int, ElmDoom.Audio.Opl.Voice )
        add chip samples =
            case ElmDoom.Audio.Opl.render range chip of
                Just ( more, after ) ->
                    ( if List.isEmpty samples then
                        more

                      else
                        List.map2 (+) more samples
                    , after
                    )

                Nothing ->
                    ( samples, chip )

        addFree : Voice -> ( List Int, List Voice ) -> ( List Int, List Voice )
        addFree voice ( samples, done ) =
            let
                ( more, chip ) =
                    add voice.chip samples
            in
            ( more, { voice | chip = chip } :: done )

        addPlaying : Playing -> ( List Int, List Playing ) -> ( List Int, List Playing )
        addPlaying playing ( samples, done ) =
            let
                voice : Voice
                voice =
                    playing.voice

                ( more, chip ) =
                    add voice.chip samples
            in
            ( more, { playing | voice = { voice | chip = chip } } :: done )

        ( freeSamples, free ) =
            List.foldl addFree ( [], [] ) player.free

        ( samplesOfAll, playingAfter ) =
            List.foldl addPlaying ( freeSamples, [] ) player.playing
    in
    ( if List.isEmpty samplesOfAll then
        List.repeat range.count 0

      else
        samplesOfAll
    , { player | free = List.reverse free, playing = List.reverse playingAfter }
    )
