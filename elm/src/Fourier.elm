module Fourier exposing (Factor, Size, Spectrum, Step, binCount, fromSpectrum, size480, size960, toSpectrum)

{-| The Fourier transform of real samples, for work on sound a frequency at a time (EchoCanceller.elm).

@docs Factor, Size, Spectrum, Step, binCount, fromSpectrum, size480, size960, toSpectrum

-}

import FlatArray exposing (FlatArray)


{-| A size to transform: twice `half` samples, with what is worked out once for it.
-}
type alias Size =
    { half : Int
    , steps : List Step
    , -- Where the steps leave each of their results
      order : FlatArray Int
    , -- cos and sin of -pi k / half, after each other
      halfTurns : FlatArray Float
    }


{-| One step of the transform, which makes each `factor` transforms of `done` numbers into one of `factor * done`.
-}
type alias Step =
    { factor : Factor
    , done : Int
    , -- For each number of a transform, how far it is turned in all of the `factor` transforms but the first: cos and sin
      turns : FlatArray Float
    }


type Factor
    = Two
    | Three
    | Four
    | Five


{-| How much there is of each frequency: `half + 1` complex numbers, the real and imaginary part of each after each other.
The first is of 0 Hz, the last of half the sample rate.
-}
type alias Spectrum =
    FlatArray Float


{-| 960 samples.
-}
size480 : Size
size480 =
    sizeOf 480 [ Four, Four, Two, Three, Five ]


{-| 1920 samples.
-}
size960 : Size
size960 =
    sizeOf 960 [ Four, Four, Four, Three, Five ]


factorInt : Factor -> Int
factorInt factor =
    case factor of
        Two ->
            2

        Three ->
            3

        Four ->
            4

        Five ->
            5


sizeOf : Int -> List Factor -> Size
sizeOf half factors =
    let
        -- `order` is of the numbers of the transforms there are so far: the first is where the steps have the first.
        { steps, order } =
            List.foldl
                (\factor before ->
                    let
                        p : Int
                        p =
                            factorInt factor

                        done : Int
                        done =
                            List.length before.order

                        turns : List Float
                        turns =
                            List.concatMap
                                (\j ->
                                    List.concatMap
                                        (\r ->
                                            let
                                                angle : Float
                                                angle =
                                                    -2 * pi * toFloat (j * r) / toFloat (done * p)
                                            in
                                            [ cos angle, sin angle ]
                                        )
                                        (List.range 1 (p - 1))
                                )
                                before.order
                    in
                    { steps = { factor = factor, done = done, turns = FlatArray.fromList turns } :: before.steps
                    , order = List.concatMap (\j -> List.map (\q -> j + done * q) (List.range 0 (p - 1))) before.order
                    }
                )
                { steps = [], order = [ 0 ] }
                factors
    in
    { half = half
    , steps = List.reverse steps
    , order = List.indexedMap Tuple.pair order |> List.sortBy Tuple.second |> List.map Tuple.first |> FlatArray.fromList
    , halfTurns =
        List.range 0 half
            |> List.concatMap (\k -> [ cos (-pi * toFloat k / toFloat half), sin (-pi * toFloat k / toFloat half) ])
            |> FlatArray.fromList
    }


binCount : Size -> Int
binCount size =
    size.half + 1


at : Int -> FlatArray Float -> Float
at i numbers =
    case FlatArray.get i numbers of
        Just number ->
            number

        Nothing ->
            0


{-| Where the steps leave result `k`.
-}
placeOf : Int -> Size -> Int
placeOf k size =
    case FlatArray.get k size.order of
        Just place ->
            2 * place

        Nothing ->
            0


{-| Twice `half` samples to their spectrum.
-}
toSpectrum : Size -> FlatArray Float -> Spectrum
toSpectrum size samples =
    -- Every other sample as the imaginary part of the one before it: half the work.
    FlatArray.fromList (takeApart size.half size (transform size samples) [])


{-| The spectrum of the even samples plus that of the odd ones, which are half a step later, from frequency `k` down.
-}
takeApart : Int -> Size -> FlatArray Float -> List Float -> List Float
takeApart k size transformed after =
    if k < 0 then
        after

    else
        let
            a : Int
            a =
                placeOf
                    (if k == size.half then
                        0

                     else
                        k
                    )
                    size

            b : Int
            b =
                placeOf
                    (if k == 0 then
                        0

                     else
                        size.half - k
                    )
                    size

            aRe : Float
            aRe =
                at a transformed

            aIm : Float
            aIm =
                at (a + 1) transformed

            bRe : Float
            bRe =
                at b transformed

            bIm : Float
            bIm =
                at (b + 1) transformed

            oddRe : Float
            oddRe =
                (aIm + bIm) / 2

            oddIm : Float
            oddIm =
                (bRe - aRe) / 2

            c : Float
            c =
                at (2 * k) size.halfTurns

            s : Float
            s =
                at (2 * k + 1) size.halfTurns
        in
        takeApart (k - 1)
            size
            transformed
            (((aRe + bRe) / 2 + oddRe * c - oddIm * s) :: ((aIm - bIm) / 2 + oddRe * s + oddIm * c) :: after)


{-| The samples that have this spectrum.
-}
fromSpectrum : Size -> Spectrum -> FlatArray Float
fromSpectrum size spectrum =
    let
        transformed : FlatArray Float
        transformed =
            transform size (FlatArray.fromList (putTogether (size.half - 1) size spectrum []))
    in
    FlatArray.fromList (inOrder (size.half - 1) (1 / toFloat (2 * size.half)) size transformed [])


{-| `takeApart` the other way around. The imaginary parts have the other sign, as that makes `transform` go backwards.
-}
putTogether : Int -> Size -> Spectrum -> List Float -> List Float
putTogether k size spectrum after =
    if k < 0 then
        after

    else
        let
            a : Int
            a =
                2 * k

            b : Int
            b =
                2 * (size.half - k)

            aRe : Float
            aRe =
                at a spectrum

            aIm : Float
            aIm =
                at (a + 1) spectrum

            bRe : Float
            bRe =
                at b spectrum

            bIm : Float
            bIm =
                at (b + 1) spectrum

            c : Float
            c =
                at a size.halfTurns

            s : Float
            s =
                at (a + 1) size.halfTurns
        in
        putTogether (k - 1)
            size
            spectrum
            ((aRe + bRe + (aRe - bRe) * s - (aIm + bIm) * c)
                :: (bIm - aIm - (aRe - bRe) * c - (aIm + bIm) * s)
                :: after
            )


inOrder : Int -> Float -> Size -> FlatArray Float -> List Float -> List Float
inOrder k scale size transformed after =
    if k < 0 then
        after

    else
        let
            place : Int
            place =
                placeOf k size
        in
        inOrder
            (k - 1)
            scale
            size
            transformed
            ((at place transformed * scale) :: (at (place + 1) transformed * -scale) :: after)


{-| The transform of `half` complex numbers, one factor at a time, with the results in another order (`Size.order`).

Each step takes a number from each of `factor` equally long stretches, and puts the results next to each other (Pease's
way), so that each number is read only once, and written to a list from its end.

-}
transform : Size -> FlatArray Float -> FlatArray Float
transform size numbers =
    List.foldl
        (\step before ->
            let
                groups : Int
                groups =
                    size.half // factorInt step.factor
            in
            FlatArray.fromList
                (case step.factor of
                    Two ->
                        twos (groups - 1) (step.done - 1) (2 * groups) step before []

                    Three ->
                        threes (groups - 1) (step.done - 1) (2 * groups) step before []

                    Four ->
                        fours (groups - 1) (step.done - 1) (2 * groups) step before []

                    Five ->
                        fives (groups - 1) (step.done - 1) (2 * groups) step before []
                )
        )
        numbers
        size.steps


{-| The turns before these, from the last again after the first.
-}
turnBefore : Int -> Step -> Int
turnBefore turn step =
    if turn == 0 then
        step.done - 1

    else
        turn - 1


twos : Int -> Int -> Int -> Step -> FlatArray Float -> List Float -> List Float
twos i turn apart step before after =
    if i < 0 then
        after

    else
        let
            aRe : Float
            aRe =
                at (2 * i) before

            aIm : Float
            aIm =
                at (2 * i + 1) before

            re : Float
            re =
                at (2 * i + apart) before

            im : Float
            im =
                at (2 * i + apart + 1) before

            c : Float
            c =
                at (2 * turn) step.turns

            s : Float
            s =
                at (2 * turn + 1) step.turns

            bRe : Float
            bRe =
                re * c - im * s

            bIm : Float
            bIm =
                re * s + im * c
        in
        twos (i - 1)
            (turnBefore turn step)
            apart
            step
            before
            ((aRe + bRe) :: (aIm + bIm) :: (aRe - bRe) :: (aIm - bIm) :: after)


threes : Int -> Int -> Int -> Step -> FlatArray Float -> List Float -> List Float
threes i turn apart step before after =
    if i < 0 then
        after

    else
        let
            aRe : Float
            aRe =
                at (2 * i) before

            aIm : Float
            aIm =
                at (2 * i + 1) before

            re1 : Float
            re1 =
                at (2 * i + apart) before

            im1 : Float
            im1 =
                at (2 * i + apart + 1) before

            c1 : Float
            c1 =
                at (4 * turn) step.turns

            s1 : Float
            s1 =
                at (4 * turn + 1) step.turns

            bRe : Float
            bRe =
                re1 * c1 - im1 * s1

            bIm : Float
            bIm =
                re1 * s1 + im1 * c1

            re2 : Float
            re2 =
                at (2 * i + 2 * apart) before

            im2 : Float
            im2 =
                at (2 * i + 2 * apart + 1) before

            c2 : Float
            c2 =
                at (4 * turn + 2) step.turns

            s2 : Float
            s2 =
                at (4 * turn + 3) step.turns

            cRe : Float
            cRe =
                re2 * c2 - im2 * s2

            cIm : Float
            cIm =
                re2 * s2 + im2 * c2

            middleRe : Float
            middleRe =
                aRe - 0.5 * (bRe + cRe)

            middleIm : Float
            middleIm =
                aIm - 0.5 * (bIm + cIm)

            -- sin (2 pi / 3)
            sideRe : Float
            sideRe =
                0.8660254037844386 * (bIm - cIm)

            sideIm : Float
            sideIm =
                0.8660254037844386 * (cRe - bRe)
        in
        threes (i - 1)
            (turnBefore turn step)
            apart
            step
            before
            ((aRe + bRe + cRe)
                :: (aIm + bIm + cIm)
                :: (middleRe + sideRe)
                :: (middleIm + sideIm)
                :: (middleRe - sideRe)
                :: (middleIm - sideIm)
                :: after
            )


fours : Int -> Int -> Int -> Step -> FlatArray Float -> List Float -> List Float
fours i turn apart step before after =
    if i < 0 then
        after

    else
        let
            aRe : Float
            aRe =
                at (2 * i) before

            aIm : Float
            aIm =
                at (2 * i + 1) before

            re1 : Float
            re1 =
                at (2 * i + apart) before

            im1 : Float
            im1 =
                at (2 * i + apart + 1) before

            c1 : Float
            c1 =
                at (6 * turn) step.turns

            s1 : Float
            s1 =
                at (6 * turn + 1) step.turns

            bRe : Float
            bRe =
                re1 * c1 - im1 * s1

            bIm : Float
            bIm =
                re1 * s1 + im1 * c1

            re2 : Float
            re2 =
                at (2 * i + 2 * apart) before

            im2 : Float
            im2 =
                at (2 * i + 2 * apart + 1) before

            c2 : Float
            c2 =
                at (6 * turn + 2) step.turns

            s2 : Float
            s2 =
                at (6 * turn + 3) step.turns

            cRe : Float
            cRe =
                re2 * c2 - im2 * s2

            cIm : Float
            cIm =
                re2 * s2 + im2 * c2

            re3 : Float
            re3 =
                at (2 * i + 3 * apart) before

            im3 : Float
            im3 =
                at (2 * i + 3 * apart + 1) before

            c3 : Float
            c3 =
                at (6 * turn + 4) step.turns

            s3 : Float
            s3 =
                at (6 * turn + 5) step.turns

            dRe : Float
            dRe =
                re3 * c3 - im3 * s3

            dIm : Float
            dIm =
                re3 * s3 + im3 * c3
        in
        fours (i - 1)
            (turnBefore turn step)
            apart
            step
            before
            ((aRe + cRe + bRe + dRe)
                :: (aIm + cIm + bIm + dIm)
                :: (aRe - cRe + bIm - dIm)
                :: (aIm - cIm - bRe + dRe)
                :: (aRe + cRe - bRe - dRe)
                :: (aIm + cIm - bIm - dIm)
                :: (aRe - cRe - bIm + dIm)
                :: (aIm - cIm + bRe - dRe)
                :: after
            )


fives : Int -> Int -> Int -> Step -> FlatArray Float -> List Float -> List Float
fives i turn apart step before after =
    if i < 0 then
        after

    else
        let
            aRe : Float
            aRe =
                at (2 * i) before

            aIm : Float
            aIm =
                at (2 * i + 1) before

            re1 : Float
            re1 =
                at (2 * i + apart) before

            im1 : Float
            im1 =
                at (2 * i + apart + 1) before

            c1 : Float
            c1 =
                at (8 * turn) step.turns

            s1 : Float
            s1 =
                at (8 * turn + 1) step.turns

            bRe : Float
            bRe =
                re1 * c1 - im1 * s1

            bIm : Float
            bIm =
                re1 * s1 + im1 * c1

            re2 : Float
            re2 =
                at (2 * i + 2 * apart) before

            im2 : Float
            im2 =
                at (2 * i + 2 * apart + 1) before

            c2 : Float
            c2 =
                at (8 * turn + 2) step.turns

            s2 : Float
            s2 =
                at (8 * turn + 3) step.turns

            cRe : Float
            cRe =
                re2 * c2 - im2 * s2

            cIm : Float
            cIm =
                re2 * s2 + im2 * c2

            re3 : Float
            re3 =
                at (2 * i + 3 * apart) before

            im3 : Float
            im3 =
                at (2 * i + 3 * apart + 1) before

            c3 : Float
            c3 =
                at (8 * turn + 4) step.turns

            s3 : Float
            s3 =
                at (8 * turn + 5) step.turns

            dRe : Float
            dRe =
                re3 * c3 - im3 * s3

            dIm : Float
            dIm =
                re3 * s3 + im3 * c3

            re4 : Float
            re4 =
                at (2 * i + 4 * apart) before

            im4 : Float
            im4 =
                at (2 * i + 4 * apart + 1) before

            c4 : Float
            c4 =
                at (8 * turn + 6) step.turns

            s4 : Float
            s4 =
                at (8 * turn + 7) step.turns

            eRe : Float
            eRe =
                re4 * c4 - im4 * s4

            eIm : Float
            eIm =
                re4 * s4 + im4 * c4

            -- cos (2 pi / 5) and cos (4 pi / 5), and below the same of sin
            nearRe : Float
            nearRe =
                aRe + 0.30901699437494745 * (bRe + eRe) - 0.8090169943749475 * (cRe + dRe)

            nearIm : Float
            nearIm =
                aIm + 0.30901699437494745 * (bIm + eIm) - 0.8090169943749475 * (cIm + dIm)

            farRe : Float
            farRe =
                aRe - 0.8090169943749475 * (bRe + eRe) + 0.30901699437494745 * (cRe + dRe)

            farIm : Float
            farIm =
                aIm - 0.8090169943749475 * (bIm + eIm) + 0.30901699437494745 * (cIm + dIm)

            nearSideRe : Float
            nearSideRe =
                0.9510565162951535 * (bIm - eIm) + 0.5877852522924731 * (cIm - dIm)

            nearSideIm : Float
            nearSideIm =
                0.9510565162951535 * (eRe - bRe) + 0.5877852522924731 * (dRe - cRe)

            farSideRe : Float
            farSideRe =
                0.5877852522924731 * (bIm - eIm) - 0.9510565162951535 * (cIm - dIm)

            farSideIm : Float
            farSideIm =
                0.5877852522924731 * (eRe - bRe) - 0.9510565162951535 * (dRe - cRe)
        in
        fives (i - 1)
            (turnBefore turn step)
            apart
            step
            before
            ((aRe + bRe + cRe + dRe + eRe)
                :: (aIm + bIm + cIm + dIm + eIm)
                :: (nearRe + nearSideRe)
                :: (nearIm + nearSideIm)
                :: (farRe + farSideRe)
                :: (farIm + farSideIm)
                :: (farRe - farSideRe)
                :: (farIm - farSideIm)
                :: (nearRe - nearSideRe)
                :: (nearIm - nearSideIm)
                :: after
            )
