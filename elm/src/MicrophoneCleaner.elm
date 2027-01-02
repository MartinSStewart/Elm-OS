module MicrophoneCleaner exposing (Clock, Heard, MicrophoneCleaner, Played, clean, init)

{-| Takes the speakers' sound out of the microphone's, in the audio process (Persist.elm). The host sends each piece the
microphone heard with what the sound card played lately (host/init/src/microphone.rs), and gets it back without the echo,
which it then sends to the program as HostMessage.MicrophoneSound.

EchoCanceller.elm does the work, but it has to be told what was played at the very time of each sample heard. The two
don't have a common clock: a USB microphone's 48000 samples a second are a few more or less than the speakers', and the
times the host gives are a bit off, each differently. So this keeps a `Clock` for each, which follows those times slowly.

@docs Clock, Heard, MicrophoneCleaner, Played, clean, init

-}

import Bytes exposing (Bytes)
import Bytes.Encode
import EchoCanceller exposing (EchoCanceller)
import FlatArray exposing (FlatArray)
import Microphone


type alias MicrophoneCleaner =
    { canceller : EchoCanceller
    , microphone : Clock
    , speakers : Clock
    , -- What was played lately, up to `speakers.time`
      played : FlatArray Float
    , -- The last sample heard, as it came
      last : Float
    }


{-| When the next sample is, in milliseconds as `Time.posixToMillis` but with a fraction, and how long samples last.
-}
type alias Clock =
    { time : Float
    , sampleMs : Float
    , sampleRate : Int
    , -- How many times the host told it
      updates : Int
    }


{-| A piece from the microphone, one channel of 16-bit little-endian samples, and when the first was heard.
-}
type alias Heard =
    { sampleRate : Int, startMs : Float, samples : Bytes, played : List Played }


{-| A piece written to the sound card, left and right 16-bit little-endian samples, and when the first is heard.
-}
type alias Played =
    { sampleRate : Int, startMs : Float, samples : Bytes }


init : MicrophoneCleaner
init =
    { canceller = EchoCanceller.init, microphone = stopped, speakers = stopped, played = FlatArray.empty, last = 0 }


stopped : Clock
stopped =
    { time = 0, sampleMs = 1, sampleRate = 0, updates = 0 }


{-| The piece without the echo, at 48 kHz, 16-bit little-endian.
-}
clean : Heard -> MicrophoneCleaner -> ( Bytes, MicrophoneCleaner )
clean heard cleaner =
    let
        withPlayed : MicrophoneCleaner
        withPlayed =
            List.foldl addPlayed cleaner heard.played

        samples : List Float
        samples =
            Microphone.decodeSamples heard.samples

        microphone : Clock
        microphone =
            follow heard withPlayed.microphone

        next : Clock
        next =
            pass (List.length samples) microphone

        atTheTime : FlatArray Float
        atTheTime =
            playedFrom
                (microphone.time + leadMs)
                ((next.time - microphone.time) / toFloat EchoCanceller.pieceLength)
                withPlayed

        at48kHz : FlatArray Float
        at48kHz =
            Microphone.at48kHz heard.sampleRate cleaner.last samples |> FlatArray.fromList

        ( cleaned, canceller ) =
            EchoCanceller.clean
                { heard =
                    FlatArray.initialize
                        EchoCanceller.pieceLength
                        (\i -> FlatArray.get i at48kHz |> Maybe.withDefault 0)
                , played = atTheTime
                }
                (if microphone.updates == 1 then
                    -- It was off, and could be another one now.
                    EchoCanceller.init

                 else
                    cleaner.canceller
                )
    in
    ( FlatArray.foldr
        (\sample after -> Bytes.Encode.signedInt16 Bytes.LE (round (32767 * clamp -1 1 sample)) :: after)
        []
        cleaned
        |> Bytes.Encode.sequence
        |> Bytes.Encode.encode
    , { canceller = canceller
      , microphone = next
      , speakers = withPlayed.speakers
      , played = forget next.time withPlayed
      , last = List.foldl (\sample _ -> sample) cleaner.last samples
      }
    )


{-| The canceller gets what is played this much later than what is heard, so that the echo still comes after it when the
host's times are a little off.
-}
leadMs : Float
leadMs =
    3


{-| The clock when the host says that its next sample is at `startMs`.

At first it believes what it is told, and then less and less: after a while, a time only moves it by 1/200 of how far off
it seems. What it is off by again and again is the sample rate's fault.

-}
follow : { a | sampleRate : Int, startMs : Float } -> Clock -> Clock
follow { sampleRate, startMs } clock =
    let
        off : Float
        off =
            startMs - clock.time

        usualMs : Float
        usualMs =
            1000 / toFloat (max 1 sampleRate)

        trust : Float
        trust =
            max 0.005 (1 / toFloat (clock.updates + 1))
    in
    if sampleRate /= clock.sampleRate then
        { time = startMs, sampleMs = usualMs, sampleRate = sampleRate, updates = 1 }

    else if abs off > 15 then
        -- It stopped for a while.
        { clock | time = startMs, updates = 1 }

    else
        { time = clock.time + trust * off
        , sampleMs =
            -- For pieces of 10 or 20 ms. No sound card is more than 0.05% off.
            clamp (usualMs * 0.9995) (usualMs * 1.0005) (clock.sampleMs * (1 + trust * trust / 4 * off / 15))
        , sampleRate = sampleRate
        , updates = clock.updates + 1
        }


pass : Int -> Clock -> Clock
pass count clock =
    { clock | time = clock.time + toFloat count * clock.sampleMs }


addPlayed : Played -> MicrophoneCleaner -> MicrophoneCleaner
addPlayed piece cleaner =
    let
        samples : FlatArray Float
        samples =
            Microphone.decodeSamples piece.samples |> middle []

        speakers : Clock
        speakers =
            follow piece cleaner.speakers
    in
    { cleaner
        | speakers = pass (FlatArray.length samples) speakers
        , played =
            if speakers.updates == 1 then
                samples

            else
                FlatArray.append cleaner.played samples
    }


{-| Left and right to one channel. Both speakers reach the microphone, each in its own way, but most sound is in the middle.
-}
middle : List Float -> List Float -> FlatArray Float
middle done samples =
    case samples of
        left :: right :: rest ->
            middle ((left + right) / 2 :: done) rest

        _ ->
            FlatArray.fromList (List.reverse done)


{-| Where in `played` a time is, with a fraction.
-}
placeAt : Float -> MicrophoneCleaner -> Float
placeAt time cleaner =
    toFloat (FlatArray.length cleaner.played) + (time - cleaner.speakers.time) / cleaner.speakers.sampleMs


{-| What was played from a time on, a sample every `stepMs`: silence where nothing was. Goes through the samples there are
in a smooth curve.
-}
playedFrom : Float -> Float -> MicrophoneCleaner -> FlatArray Float
playedFrom time stepMs cleaner =
    let
        first : Float
        first =
            placeAt time cleaner

        step : Float
        step =
            stepMs / cleaner.speakers.sampleMs

        at : Int -> Float
        at i =
            FlatArray.get i cleaner.played |> Maybe.withDefault 0
    in
    if first >= toFloat (FlatArray.length cleaner.played) then
        FlatArray.repeat EchoCanceller.pieceLength 0

    else
        FlatArray.initialize EchoCanceller.pieceLength
            (\i ->
                let
                    place : Float
                    place =
                        first + toFloat i * step

                    whole : Int
                    whole =
                        floor place

                    part : Float
                    part =
                        place - toFloat whole

                    a : Float
                    a =
                        at (whole - 1)

                    b : Float
                    b =
                        at whole

                    c : Float
                    c =
                        at (whole + 1)

                    d : Float
                    d =
                        at (whole + 2)
                in
                b + part / 2 * (c - a + part * (2 * a - 5 * b + 4 * c - d + part * (3 * (b - c) + d - a)))
            )


{-| What was played after a time, and a little before it.
-}
forget : Float -> MicrophoneCleaner -> FlatArray Float
forget time cleaner =
    FlatArray.slice
        (floor (placeAt time cleaner)
            - 100
            |> max (FlatArray.length cleaner.played - cleaner.speakers.sampleRate)
            |> max 0
        )
        (FlatArray.length cleaner.played)
        cleaner.played
