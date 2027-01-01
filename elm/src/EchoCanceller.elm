module EchoCanceller exposing (Band, EchoCanceller, Part, Played, Rest, clean, init, pieceLength)

{-| Takes what the speakers play out of what the microphone hears, so that the others in a call don't hear themselves.

It knows what was played (PlayedSound.elm), but not how that sounds by the time it reaches the microphone: later,
quieter, and mixed with its echoes from the walls. That it learns all the time, whatever the computer and the room:

1.  `takeOutEcho` keeps a guess of the way from the speakers to the microphone, as a filter for the last 160 ms played.
    What the filter makes of them is taken off what was heard, and what is left says how to make the filter better. How
    much it learns from each piece depends on how sure it is already, and on how loud everything else is, so someone
    speaking here doesn't confuse it (a Kalman filter for each frequency: Enzner and Vary, "Frequency-domain adaptive
    Kalman filter for acoustic echo control in hands-free telephones", 2006; in parts, as Kuech, Mabande and Enzner,
    "State-space architecture of the partitioned-block-based acoustic echo controller", 2014).

2.  `quietenRest` turns down the frequencies where most of what is left still is echo: small speakers add sounds of their
    own that no such filter can make. It learns how much of the echo usually stays, and never goes below the noise in
    the room, so that this doesn't come and go.

@docs Band, EchoCanceller, Part, Played, Rest, clean, init, pieceLength

-}

import FlatArray exposing (FlatArray)
import Fourier


type alias EchoCanceller =
    { -- The last `partCount` pieces played, each as the spectrum of it and the one before it. The newest is first.
      played : List Played
    , lastPlayed : FlatArray Float
    , -- The filter: a part for each of those.
      parts : List Part
    , -- Which part `shorten` is for next
      turn : Int
    , -- How loud all but the echo is, by frequency
      others : FlatArray Float
    , rest : Rest
    }


type alias Played =
    { spectrum : Fourier.Spectrum
    , -- How loud each frequency is, squared
      loudness : FlatArray Float
    }


type alias Part =
    { filter : Fourier.Spectrum
    , -- By frequency, how far off the filter may be, squared
      doubt : FlatArray Float
    }


{-| What `quietenRest` keeps.
-}
type alias Rest =
    { -- The last half window of what was left, and of the echo that was taken out
      left : FlatArray Float
    , echo : FlatArray Float
    , -- The second half of the last window, which the next one's first half is added to
      unfinished : FlatArray Float
    , bands : FlatArray Band
    , -- Counts the windows, for `Band.quietest`
      windows : Int
    }


type alias Band =
    { -- How loud the echo taken out was, fading slowly after it ends
      echo : Float
    , -- How loud what is left of the echo usually is, compared to that
      leak : Float
    , -- How loud what is left was lately
      loudness : Float
    , -- The least that was in the last second or two, and since the last whole second
      quietest : Float
    , quietestSince : Float
    }


{-| The samples in a piece: 20 ms at 48 kHz.
-}
pieceLength : Int
pieceLength =
    960


partCount : Int
partCount =
    8


init : EchoCanceller
init =
    { played = List.repeat partCount { spectrum = FlatArray.repeat (2 * bins) 0, loudness = FlatArray.repeat bins 0 }
    , lastPlayed = silence
    , parts =
        List.map
            (\part ->
                { filter = FlatArray.repeat (2 * bins) 0
                , -- The first sound to arrive is the loudest, and its echoes die away.
                  doubt = FlatArray.repeat bins (0.6 ^ toFloat part)
                }
            )
            (List.range 0 (partCount - 1))
    , turn = 0
    , others = FlatArray.empty
    , rest =
        { left = FlatArray.repeat hop 0
        , echo = FlatArray.repeat hop 0
        , unfinished = FlatArray.repeat hop 0
        , bands = FlatArray.empty
        , windows = 0
        }
    }


bins : Int
bins =
    Fourier.binCount Fourier.size960


silence : FlatArray Float
silence =
    FlatArray.repeat pieceLength 0


at : Int -> FlatArray Float -> Float
at i numbers =
    case FlatArray.get i numbers of
        Just number ->
            number

        Nothing ->
            0


{-| The next piece heard, and what the speakers played during it, both `pieceLength` samples from -1 to 1. Gives what was
heard without the echo, 10 ms later than it came in.
-}
clean : { heard : FlatArray Float, played : FlatArray Float } -> EchoCanceller -> ( FlatArray Float, EchoCanceller )
clean piece canceller =
    let
        ( { left, echo }, learned ) =
            takeOutEcho piece canceller

        ( first, middle ) =
            quietenRest { left = FlatArray.slice 0 hop left, echo = FlatArray.slice 0 hop echo } canceller.rest

        ( second, rest ) =
            quietenRest
                { left = FlatArray.slice hop pieceLength left, echo = FlatArray.slice hop pieceLength echo }
                middle
    in
    ( FlatArray.append first second, { learned | rest = rest } )



-- TAKING OUT THE ECHO


{-| How much of the filter stays true for the next piece, squared: people and computers move.
-}
staysTrue : Float
staysTrue =
    0.998 * 0.998


takeOutEcho :
    { heard : FlatArray Float, played : FlatArray Float }
    -> EchoCanceller
    -> ( { left : FlatArray Float, echo : FlatArray Float }, EchoCanceller )
takeOutEcho { heard, played } canceller =
    let
        newest : Fourier.Spectrum
        newest =
            Fourier.toSpectrum Fourier.size960 (FlatArray.append canceller.lastPlayed played)

        spectra : List Played
        spectra =
            { spectrum = newest, loudness = FlatArray.initialize bins (\k -> power k newest) }
                :: List.take (partCount - 1) canceller.played

        both : List ( Played, Part )
        both =
            List.map2 Tuple.pair spectra canceller.parts

        -- Its first half is wrong, as the filter also needs what was before that.
        echo : FlatArray Float
        echo =
            filterAll (bins - 1) both []
                |> FlatArray.fromList
                |> Fourier.fromSpectrum Fourier.size960
                |> FlatArray.slice pieceLength (2 * pieceLength)

        left : FlatArray Float
        left =
            FlatArray.indexedMap (\i sample -> sample - at i echo) heard

        leftSpectrum : Fourier.Spectrum
        leftSpectrum =
            Fourier.toSpectrum Fourier.size960 (FlatArray.append silence left)

        others : FlatArray Float
        others =
            FlatArray.initialize bins
                (\k ->
                    if FlatArray.isEmpty canceller.others then
                        power k leftSpectrum

                    else
                        0.7 * at k canceller.others + 0.3 * power k leftSpectrum
                )

        -- 1 / how loud what is left would be, going by the doubts
        perExpected : FlatArray Float
        perExpected =
            FlatArray.indexedMap (\k loudness -> 1 / doubtfulLoudness k both (loudness + 1.0e-5)) others

        -- What is left, compared to that
        surprise : Fourier.Spectrum
        surprise =
            FlatArray.indexedMap (\i x -> x * at (i // 2) perExpected) leftSpectrum

        learn : Int -> ( Played, Part ) -> Part
        learn index ( { spectrum, loudness }, part ) =
            let
                filter : Fourier.Spectrum
                filter =
                    FlatArray.fromList (improve (bins - 1) spectrum surprise part [])
            in
            { filter =
                if index == canceller.turn then
                    shorten filter

                else
                    filter
            , doubt =
                FlatArray.indexedMap
                    (\k doubt ->
                        staysTrue
                            * (1 - 0.5 * doubt * at k perExpected * at k loudness)
                            * doubt
                            + (1 - staysTrue)
                            * power k part.filter
                            + 1.0e-9
                    )
                    part.doubt
            }
    in
    ( { left = left, echo = echo }
    , { canceller
        | played = spectra
        , lastPlayed = played
        , parts = List.indexedMap learn both
        , turn = modBy partCount (canceller.turn + 1)
        , others = others
      }
    )


{-| How loud a frequency is, squared.
-}
power : Int -> Fourier.Spectrum -> Float
power k spectrum =
    let
        re : Float
        re =
            at (2 * k) spectrum

        im : Float
        im =
            at (2 * k + 1) spectrum
    in
    re * re + im * im


{-| What the whole filter makes of all that was played, from frequency `k` down.
-}
filterAll : Int -> List ( Played, Part ) -> List Float -> List Float
filterAll k both after =
    if k < 0 then
        after

    else
        filterAll (k - 1) both (filterOne k both 0 0 after)


filterOne : Int -> List ( Played, Part ) -> Float -> Float -> List Float -> List Float
filterOne k both sumRe sumIm after =
    case both of
        ( { spectrum }, { filter } ) :: rest ->
            let
                aRe : Float
                aRe =
                    at (2 * k) spectrum

                aIm : Float
                aIm =
                    at (2 * k + 1) spectrum

                bRe : Float
                bRe =
                    at (2 * k) filter

                bIm : Float
                bIm =
                    at (2 * k + 1) filter
            in
            filterOne k rest (sumRe + aRe * bRe - aIm * bIm) (sumIm + aRe * bIm + aIm * bRe) after

        [] ->
            sumRe :: sumIm :: after


{-| How loud the echo at a frequency could be that the filter doesn't take out, added to `sum`.
-}
doubtfulLoudness : Int -> List ( Played, Part ) -> Float -> Float
doubtfulLoudness k both sum =
    case both of
        ( { loudness }, { doubt } ) :: rest ->
            doubtfulLoudness k rest (sum + at k loudness * at k doubt)

        [] ->
            sum


{-| A part of the filter changed to explain more of the surprise, from frequency `k` down.
-}
improve : Int -> Fourier.Spectrum -> Fourier.Spectrum -> Part -> List Float -> List Float
improve k spectrum surprise part after =
    if k < 0 then
        after

    else
        let
            re : Float
            re =
                at (2 * k) spectrum

            im : Float
            im =
                at (2 * k + 1) spectrum

            surpriseRe : Float
            surpriseRe =
                at (2 * k) surprise

            surpriseIm : Float
            surpriseIm =
                at (2 * k + 1) surprise

            doubt : Float
            doubt =
                at k part.doubt
        in
        improve (k - 1)
            spectrum
            surprise
            part
            ((at (2 * k) part.filter + doubt * (re * surpriseRe + im * surpriseIm))
                :: (at (2 * k + 1) part.filter + doubt * (re * surpriseIm - im * surpriseRe))
                :: after
            )


{-| A part of the filter is for one piece's length of delays, but learning a frequency at a time also gives it later ones,
which would come out as sound at the wrong time. Taking them out is slow, so each piece it is done to another part.
-}
shorten : Fourier.Spectrum -> Fourier.Spectrum
shorten filter =
    Fourier.toSpectrum Fourier.size960
        (FlatArray.append (FlatArray.slice 0 pieceLength (Fourier.fromSpectrum Fourier.size960 filter)) silence)



-- TURNING DOWN WHAT IS LEFT OF IT


{-| Samples from one window to the next. A window is twice as long, and each fades in while the one before fades out.
-}
hop : Int
hop =
    pieceLength // 2


window : FlatArray Float
window =
    FlatArray.initialize (2 * hop) (\i -> sin (pi * toFloat i / toFloat (2 * hop)))


{-| The bands' middles, in the 50 Hz steps of a window's spectrum: narrow for low sounds and wide for high ones, as ears
hear them.
-}
middles : FlatArray Float
middles =
    [ 1
    , 3
    , 5
    , 7
    , 9
    , 11
    , 13.5
    , 16.5
    , 20
    , 24
    , 28.5
    , 34
    , 40.5
    , 48
    , 57
    , 68
    , 81
    , 96
    , 114
    , 135
    , 160
    , 192
    , 232
    , 282
    , 345
    , 430
    ]
        |> FlatArray.fromList


bandCount : Int
bandCount =
    FlatArray.length middles


{-| Where each frequency is between the bands' middles: 3.25 is a quarter of the way from band 3 to band 4.
-}
places : FlatArray Float
places =
    FlatArray.initialize (hop + 1)
        (\k ->
            let
                below : Int
                below =
                    FlatArray.foldl
                        (\middle count ->
                            if middle <= toFloat k then
                                count + 1

                            else
                                count
                        )
                        0
                        middles
                        - 1

                from : Float
                from =
                    at below middles
            in
            if below < 0 then
                0

            else if below >= bandCount - 1 then
                toFloat (bandCount - 1)

            else
                toFloat below + (toFloat k - from) / (at (below + 1) middles - from)
        )


{-| How loud each band is, squared.
-}
loudnesses : Fourier.Spectrum -> FlatArray Float
loudnesses spectrum =
    FlatArray.initialize bandCount
        (\band ->
            let
                from : Int
                from =
                    if band == 0 then
                        0

                    else
                        ceiling (at (band - 1) middles)

                to : Int
                to =
                    if band == bandCount - 1 then
                        hop

                    else
                        floor (at (band + 1) middles)
            in
            addLoudness (to - from + 1) from (toFloat band) spectrum 1.0e-8
        )


addLoudness : Int -> Int -> Float -> Fourier.Spectrum -> Float -> Float
addLoudness left k band spectrum sum =
    if left <= 0 then
        sum

    else
        addLoudness (left - 1) (k + 1) band spectrum (sum + (1 - abs (at k places - band)) * power k spectrum)


{-| The next half window of what `takeOutEcho` left, and of the echo it took out. Gives the half window before that.
-}
quietenRest : { left : FlatArray Float, echo : FlatArray Float } -> Rest -> ( FlatArray Float, Rest )
quietenRest { left, echo } rest =
    let
        windowed : FlatArray Float -> FlatArray Float -> Fourier.Spectrum
        windowed before after =
            FlatArray.append before after
                |> FlatArray.indexedMap (\i sample -> sample * at i window)
                |> Fourier.toSpectrum Fourier.size480

        leftSpectrum : Fourier.Spectrum
        leftSpectrum =
            windowed rest.left left

        echoSpectrum : Fourier.Spectrum
        echoSpectrum =
            windowed rest.echo echo

        leftLoudness : FlatArray Float
        leftLoudness =
            loudnesses leftSpectrum

        echoLoudness : FlatArray Float
        echoLoudness =
            loudnesses echoSpectrum

        heardLoudness : FlatArray Float
        heardLoudness =
            FlatArray.indexedMap (\i x -> x + at i echoSpectrum) leftSpectrum |> loudnesses

        bands : FlatArray Band
        bands =
            FlatArray.initialize bandCount
                (\i ->
                    nextBand (modBy 100 rest.windows == 99)
                        { left = at i leftLoudness, echo = at i echoLoudness }
                        (FlatArray.get i rest.bands |> Maybe.withDefault (firstBand (at i leftLoudness)))
                )

        gains : FlatArray Float
        gains =
            FlatArray.indexedMap (\i band -> gain { left = at i leftLoudness, heard = at i heardLoudness } band) bands

        quieter : FlatArray Float
        quieter =
            leftSpectrum
                |> FlatArray.indexedMap
                    (\i x ->
                        let
                            place : Float
                            place =
                                at (i // 2) places

                            below : Int
                            below =
                                floor place

                            above : Float
                            above =
                                place - toFloat below
                        in
                        x * (at below gains * (1 - above) + at (below + 1) gains * above)
                    )
                |> Fourier.fromSpectrum Fourier.size480
                |> FlatArray.indexedMap (\i sample -> sample * at i window)
    in
    ( FlatArray.indexedMap (\i sample -> sample + at i quieter) rest.unfinished
    , { left = left
      , echo = echo
      , unfinished = FlatArray.slice hop (2 * hop) quieter
      , bands = bands
      , windows = rest.windows + 1
      }
    )


firstBand : Float -> Band
firstBand loudness =
    { echo = 0, leak = 1, loudness = loudness, quietest = loudness, quietestSince = loudness }


nextBand : Bool -> { left : Float, echo : Float } -> Band -> Band
nextBand isWholeSecond { left, echo } band =
    let
        loudness : Float
        loudness =
            0.8 * band.loudness + 0.2 * left

        quietest : Float
        quietest =
            min band.quietest loudness

        quietestSince : Float
        quietestSince =
            min band.quietestSince loudness

        newEcho : Float
        newEcho =
            max echo (0.6 * band.echo)
    in
    { echo = newEcho
    , leak =
        if newEcho > 1.0e-5 && newEcho > 0.15 * quietest then
            -- About the level that what is left is above for 3 of 8 windows: someone speaking here makes it a lot louder,
            -- but not all the time, and that shouldn't count.
            clamp 0.003
                100
                (if left > band.leak * newEcho then
                    band.leak * 1.05

                 else
                    band.leak * 0.97
                )

        else
            band.leak
    , loudness = loudness
    , quietest =
        if isWholeSecond then
            quietestSince

        else
            quietest
    , quietestSince =
        if isWholeSecond then
            loudness

        else
            quietestSince
    }


{-| What to multiply a band with.
-}
gain : { left : Float, heard : Float } -> Band -> Float
gain { left, heard } band =
    let
        withoutEcho : Float
        withoutEcho =
            sqrt (max 0 (1 - 3 * band.leak * band.echo / left))

        -- The filter can be wrong, but not make it louder than it was.
        noLouder : Float
        noLouder =
            min 1 (sqrt (heard / left))

        toNoise : Float
        toNoise =
            min 1 (sqrt (1.5 * band.quietest / left))
    in
    max toNoise (withoutEcho * noLouder)
