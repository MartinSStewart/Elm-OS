module Doom.Sounds exposing (Effect, Progress, Song, Sound, Sounds, audio, frame, none, perform, resume, wait)

{-| What Doom plays: it says what starts and stops (ElmDoom.Audio), and this is what is playing now.

Its sound effects are on channels (3 of them), each a sound at a volume and a place between left and right. The music
is worked out as it plays (ElmDoom.Audio.Music).

-}

import Audio exposing (Audio)
import AudioFile exposing (AudioFile)
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import Duration exposing (Duration)
import ElmDoom.Audio
import ElmDoom.Audio.Music
import ElmDoom.Wad
import LargeData
import Quantity
import Time


type alias Sounds =
    { -- By channel.
      playing : Dict Int Sound
    , song : Maybe Song
    , -- 0 to 127.
      songVolume : Int
    }


type alias Sound =
    { lump : String, effect : Effect, startAt : Time.Posix, volume : Int, separation : Int }


{-| A sound from only the left speaker, and from only the right.
-}
type alias Effect =
    { left : Audio.Source, right : Audio.Source }


type alias Song =
    { file : AudioFile
    , isLooping : Bool
    , -- Doom paused it.
      isPaused : Bool
    , progress : Progress
    }


{-| `from` is how long it had played, more than once through perhaps.
-}
type Progress
    = Playing { startAt : Time.Posix, from : Duration }
    | Stopped Duration


none : Sounds
none =
    { playing = Dict.empty, song = Nothing, songVolume = 0 }


{-| How long after Doom says so a sound starts: time for the audio process to mix it.
-}
delay : Duration
delay =
    Duration.milliseconds 50


perform : ElmDoom.Wad.Wad -> Time.Posix -> ElmDoom.Audio.Command -> Sounds -> Sounds
perform wad now command sounds =
    case command of
        ElmDoom.Audio.StartSound { channel, lump, volume, separation } ->
            let
                -- Often the same sound again while it still plays, as a chaingun's.
                playingNow : Maybe Effect
                playingNow =
                    Dict.values sounds.playing
                        |> List.filter (\sound -> sound.lump == lump)
                        |> List.head
                        |> Maybe.map .effect
            in
            case
                case playingNow of
                    Just effect ->
                        Just effect

                    Nothing ->
                        ElmDoom.Wad.lump lump wad |> Maybe.andThen readEffect
            of
                Just effect ->
                    { sounds
                        | playing =
                            Dict.insert
                                channel
                                { lump = lump
                                , effect = effect
                                , startAt = Duration.addTo now delay
                                , volume = volume
                                , separation = separation
                                }
                                sounds.playing
                    }

                Nothing ->
                    { sounds | playing = Dict.remove channel sounds.playing }

        ElmDoom.Audio.UpdateSound { channel, volume, separation } ->
            { sounds
                | playing =
                    Dict.update
                        channel
                        (Maybe.map (\sound -> { sound | volume = volume, separation = separation }))
                        sounds.playing
            }

        ElmDoom.Audio.StopSound channel ->
            { sounds | playing = Dict.remove channel sounds.playing }

        ElmDoom.Audio.PlayMusic { lump, looping } ->
            { sounds | song = startSong wad now lump looping }

        ElmDoom.Audio.StopMusic ->
            { sounds | song = Nothing }

        ElmDoom.Audio.PauseMusic ->
            { sounds | song = Maybe.map (\song -> stopSong now { song | isPaused = True }) sounds.song }

        ElmDoom.Audio.ResumeMusic ->
            resume now { sounds | song = Maybe.map (\song -> { song | isPaused = False }) sounds.song }

        ElmDoom.Audio.MusicVolume volume ->
            { sounds | songVolume = volume }

        ElmDoom.Audio.SfxVolume _ ->
            -- It is in the sounds' own volumes.
            sounds


startSong : ElmDoom.Wad.Wad -> Time.Posix -> String -> Bool -> Maybe Song
startSong wad now lump isLooping =
    Maybe.map2 (\instruments notes -> ElmDoom.Audio.Music.toFile { instruments = instruments, notes = notes })
        (ElmDoom.Wad.lump "GENMIDI" wad)
        (ElmDoom.Wad.lump lump wad)
        |> Maybe.andThen (\bytes -> AudioFile.fromBytes (LargeData.set bytes) |> Result.toMaybe)
        |> Maybe.map
            (\file ->
                { file = file
                , isLooping = isLooping
                , isPaused = False
                , progress = Playing { startAt = Duration.addTo now delay, from = Quantity.zero }
                }
            )


stopSong : Time.Posix -> Song -> Song
stopSong now song =
    case song.progress of
        Playing { startAt, from } ->
            { song | progress = Stopped (Quantity.plus from (Quantity.max Quantity.zero (Duration.from startAt now))) }

        Stopped _ ->
            song


{-| Silence until `resume`, while the game waits: the music goes on from here then.
-}
wait : Time.Posix -> Sounds -> Sounds
wait now sounds =
    { sounds | playing = Dict.empty, song = Maybe.map (stopSong now) sounds.song }


resume : Time.Posix -> Sounds -> Sounds
resume now sounds =
    { sounds
        | song =
            Maybe.map
                (\song ->
                    case song.progress of
                        Stopped from ->
                            if song.isPaused then
                                song

                            else
                                { song | progress = Playing { startAt = Duration.addTo now delay, from = from } }

                        Playing _ ->
                            song
                )
                sounds.song
    }


{-| Lets go of the sounds that are over, some time after their ends as the audio process is behind a little.
-}
frame : Time.Posix -> Sounds -> Sounds
frame now sounds =
    { sounds
        | playing =
            Dict.filter
                (\_ { effect, startAt } ->
                    Duration.inSeconds (Duration.from startAt now) < Duration.inSeconds (Audio.length effect.left) + 0.2
                )
                sounds.playing
    }


audio : Sounds -> Audio
audio sounds =
    Audio.group (songAudio sounds :: List.concatMap soundAudio (Dict.values sounds.playing))


songAudio : Sounds -> Audio
songAudio sounds =
    case sounds.song of
        Just song ->
            case song.progress of
                Playing { startAt, from } ->
                    let
                        source : Audio.Source
                        source =
                            Audio.fromFile song.file

                        length : Duration
                        length =
                            Audio.length source
                    in
                    Audio.audioWithConfig
                        (if song.isLooping then
                            { loop = Just { loopStart = Quantity.zero, loopEnd = length }
                            , startAt = Quantity.fractionalModBy length from
                            }

                         else
                            { loop = Nothing, startAt = from }
                        )
                        source
                        startAt
                        |> Audio.scaleVolume (ElmDoom.Audio.Music.volumeOf sounds.songVolume)

                Stopped _ ->
                    Audio.silence

        Nothing ->
            Audio.silence


{-| `separation` goes from 0 (left) to 254 (right).
-}
soundAudio : Sound -> List Audio
soundAudio sound =
    let
        side : Int -> Float
        side share =
            toFloat (clamp 0 254 share * clamp 0 127 sound.volume // 127) / 255
    in
    [ Audio.audio sound.effect.left sound.startAt |> Audio.scaleVolume (side (254 - sound.separation))
    , Audio.audio sound.effect.right sound.startAt |> Audio.scaleVolume (side sound.separation)
    ]


{-| A sound in a WAD: the number 3, how many samples a second it has, how many samples, and those, with 8 bits
each. The first and last 16 of them aren't meant to be heard.
-}
readEffect : Bytes -> Maybe Effect
readEffect lump =
    Bytes.Decode.decode
        (Bytes.Decode.map3 (\kind rate count -> { kind = kind, rate = rate, count = min count (Bytes.width lump - 8) })
            (Bytes.Decode.unsignedInt16 Bytes.LE)
            (Bytes.Decode.unsignedInt16 Bytes.LE)
            (Bytes.Decode.unsignedInt32 Bytes.LE)
            |> Bytes.Decode.andThen
                (\{ kind, rate, count } ->
                    if kind == 3 && rate > 0 && count > 48 then
                        Bytes.Decode.map2 (\_ samples -> ( rate, samples ))
                            (Bytes.Decode.bytes 16)
                            (Bytes.Decode.loop ( count - 32, [] )
                                (\( left, done ) ->
                                    if left <= 0 then
                                        Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse done))

                                    else
                                        Bytes.Decode.map
                                            (\sample -> Bytes.Decode.Loop ( left - 1, (sample - 128) * 256 :: done ))
                                            Bytes.Decode.unsignedInt8
                                )
                            )

                    else
                        Bytes.Decode.fail
                )
        )
        lump
        |> Maybe.andThen
            (\( rate, samples ) ->
                Maybe.map2 Effect
                    (stereo rate (List.map (\sample -> ( sample, 0 )) samples))
                    (stereo rate (List.map (\sample -> ( 0, sample )) samples))
            )


{-| A sound from its samples, left and right, as a WAV file is what Audio reads those from.
-}
stereo : Int -> List ( Int, Int ) -> Maybe Audio.Source
stereo rate samples =
    let
        size : Int
        size =
            4 * List.length samples

        short : Int -> Bytes.Encode.Encoder
        short =
            Bytes.Encode.unsignedInt16 Bytes.LE

        long : Int -> Bytes.Encode.Encoder
        long =
            Bytes.Encode.unsignedInt32 Bytes.LE
    in
    Bytes.Encode.sequence
        [ Bytes.Encode.string "RIFF"
        , long (36 + size)
        , Bytes.Encode.string "WAVEfmt "
        , long 16
        , short 1
        , short 2
        , long rate
        , long (4 * rate)
        , short 4
        , short 16
        , Bytes.Encode.string "data"
        , long size
        , Bytes.Encode.sequence
            (List.map
                (\( left, right ) ->
                    Bytes.Encode.sequence
                        [ Bytes.Encode.signedInt16 Bytes.LE left, Bytes.Encode.signedInt16 Bytes.LE right ]
                )
                samples
            )
        ]
        |> Bytes.Encode.encode
        |> Audio.fromWav
        |> Result.toMaybe
