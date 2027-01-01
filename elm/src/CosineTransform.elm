module CosineTransform exposing (Transform, transform, cosines)

{-| The cosine transform that turns a block's lines into waves, for the sound decoders (Aac.elm,
Vorbis.elm).

@docs Transform, transform, cosines

-}

import Bitwise
import FlatArray exposing (FlatArray)


at : Int -> FlatArray Int -> Int
at i array =
    FlatArray.get i array |> Maybe.withDefault 0


number : Int -> FlatArray Float -> Float
number i array =
    FlatArray.get i array |> Maybe.withDefault 0


{-| What `cosines` needs for a number of lines: the angles to turn its numbers by before and after the
Fourier transform (as cosine, sine, cosine...), and where that leaves each of its results.
-}
type alias Transform =
    { size : Int
    , before : FlatArray Float
    , after : FlatArray Float
    , places : FlatArray Int
    , steps : List Int
    , volume : Float
    }


{-| For this many lines, a power of 2 from 32 to 4096. The results are multiplied by `volume`.
-}
transform : { size : Int, volume : Float } -> Transform
transform { size, volume } =
    let
        turns : (Int -> Float) -> FlatArray Float
        turns angle =
            FlatArray.initialize size
                (\i ->
                    if Bitwise.and i 1 == 0 then
                        cos (angle (i // 2))

                    else
                        sin (angle (i // 2))
                )

        steps : List Int
        steps =
            stepsFor (size // 2) []

        -- The number with the same digits the other way round, when each has its step's base.
        turnedRound : List Int -> Int -> Int -> Int
        turnedRound left i done =
            case left of
                base :: rest ->
                    turnedRound rest (i // base) (done * base + modBy base i)

                [] ->
                    done
    in
    { size = size
    , before = turns (\i -> pi * toFloat (4 * i + 1) / toFloat (4 * size))
    , after = turns (\i -> pi * toFloat i / toFloat size)
    , places = FlatArray.initialize (size // 2) (\i -> turnedRound steps i 0)
    , steps = steps
    , volume = volume
    }


{-| How many numbers each step of the Fourier transform of `size` numbers takes at a time: eight, after
as many steps of two as it needs for that.
-}
stepsFor : Int -> List Int -> List Int
stepsFor size steps =
    if size <= 1 then
        steps

    else if modBy 8 size == 0 then
        stepsFor (size // 8) (8 :: steps)

    else
        stepsFor (size // 2) (2 :: steps)


{-| The cosine transform (type 4) of `size` lines from this one on: number n is the sum over k of line k times
cos(pi (2n + 1) (2k + 1) / (4 size)). It is a Fourier transform of half as many complex numbers, each made of two
of the lines.
-}
cosines : Transform -> Int -> FlatArray Float -> FlatArray Float
cosines how start lines =
    let
        folded : FlatArray Float
        folded =
            FlatArray.initialize how.size
                (\i ->
                    let
                        even : Int
                        even =
                            Bitwise.and i -2

                        a : Float
                        a =
                            number (start + even) lines

                        b : Float
                        b =
                            number (start + how.size - 1 - even) lines

                        c : Float
                        c =
                            number even how.before

                        s : Float
                        s =
                            number (even + 1) how.before
                    in
                    if i == even then
                        a * c + b * s

                    else
                        b * c - a * s
                )

        half : Int
        half =
            how.size // 2

        transformed : FlatArray Float
        transformed =
            fourier half (rootCount // half) how.steps 1 folded
    in
    FlatArray.initialize how.size
        (\i ->
            let
                isEven : Bool
                isEven =
                    Bitwise.and i 1 == 0

                k : Int
                k =
                    if isEven then
                        i

                    else
                        how.size - 1 - i

                place : Int
                place =
                    2 * at (Bitwise.shiftRightBy 1 k) how.places

                re : Float
                re =
                    number place transformed

                im : Float
                im =
                    number (place + 1) transformed

                c : Float
                c =
                    number k how.after

                s : Float
                s =
                    number (k + 1) how.after
            in
            if isEven then
                how.volume * (re * c + im * s)

            else
                how.volume * (re * s - im * c)
        )


{-| The Fourier transform of `size` complex numbers, in steps that each take eight (or two) at a
time from as far apart as they can be. `done` is how much of it is done: the product of the steps before. It
leaves the results in the order of their numbers' digits the other way round (`Transform.places`).
-}
fourier : Int -> Int -> List Int -> Int -> FlatArray Float -> FlatArray Float
fourier size rootStep steps done values =
    case steps of
        [] ->
            values

        8 :: rest ->
            fourier
                size
                rootStep
                rest
                (8 * done)
                (FlatArray.fromList (eights values (size // 4) (rootStep * done) done (size // 8 - 1) []))

        _ :: rest ->
            fourier
                size
                rootStep
                rest
                (2 * done)
                (FlatArray.fromList (pairs values size (rootStep * done) done (size // 2 - 1) []))


{-| The two results of each two numbers up to this one, in front of the list, as `eights`.
-}
pairs : FlatArray Float -> Int -> Int -> Int -> Int -> List Float -> List Float
pairs values gap rootStep done i results =
    if i < 0 then
        results

    else
        let
            re : Float
            re =
                number (2 * i) values

            im : Float
            im =
                number (2 * i + 1) values

            reOther : Float
            reOther =
                number (2 * i + gap) values

            imOther : Float
            imOther =
                number (2 * i + gap + 1) values

            root : Int
            root =
                2 * rootStep * (i // done)
        in
        pairs values
            gap
            rootStep
            done
            (i - 1)
            (re
                + reOther
                :: im
                + imOther
                :: turnRe root (re - reOther) (im - imOther)
                :: turnIm root (re - reOther) (im - imOther)
                :: results
            )


{-| The eight results of each eight numbers up to this one, in front of the list. `gap` is between two of
the eight, counting both parts of the numbers.
-}
eights : FlatArray Float -> Int -> Int -> Int -> Int -> List Float -> List Float
eights values gap rootStep done i results =
    if i < 0 then
        results

    else
        let
            re : Int -> Float
            re k =
                number (2 * i + k * gap) values

            im : Int -> Float
            im k =
                number (2 * i + k * gap + 1) values

            -- Four of the even ones and four of the odd ones... (A to H are their numbers, 0 to 7)
            rAE =
                re 0 + re 4

            iAE =
                im 0 + im 4

            rE =
                re 0 - re 4

            iE =
                im 0 - im 4

            rCG =
                re 2 + re 6

            iCG =
                im 2 + im 6

            rG =
                im 2 - im 6

            iG =
                re 6 - re 2

            rBF =
                re 1 + re 5

            iBF =
                im 1 + im 5

            rF =
                re 1 - re 5

            iF =
                im 1 - im 5

            rDH =
                re 3 + re 7

            iDH =
                im 3 + im 7

            rH =
                im 3 - im 7

            iH =
                re 7 - re 3

            erA =
                rAE + rCG

            eiA =
                iAE + iCG

            erC =
                rAE - rCG

            eiC =
                iAE - iCG

            erB =
                rE + rG

            eiB =
                iE + iG

            erD =
                rE - rG

            eiD =
                iE - iG

            orA =
                rBF + rDH

            oiA =
                iBF + iDH

            -- ... the odd ones turned by an eighth of a circle for each.
            orC =
                iBF - iDH

            oiC =
                rDH - rBF

            orB =
                (rF + rH + iF + iH) * sqrtHalf

            oiB =
                (iF + iH - rF - rH) * sqrtHalf

            orD =
                (iF - iH - rF + rH) * sqrtHalf

            oiD =
                (rH - rF - iF + iH) * sqrtHalf

            root : Int
            root =
                2 * rootStep * (i // done)
        in
        eights values
            gap
            rootStep
            done
            (i - 1)
            (erA
                + orA
                :: eiA
                + oiA
                :: turnRe root (erB + orB) (eiB + oiB)
                :: turnIm root (erB + orB) (eiB + oiB)
                :: turnRe (2 * root) (erC + orC) (eiC + oiC)
                :: turnIm (2 * root) (erC + orC) (eiC + oiC)
                :: turnRe (3 * root) (erD + orD) (eiD + oiD)
                :: turnIm (3 * root) (erD + orD) (eiD + oiD)
                :: turnRe (4 * root) (erA - orA) (eiA - oiA)
                :: turnIm (4 * root) (erA - orA) (eiA - oiA)
                :: turnRe (5 * root) (erB - orB) (eiB - oiB)
                :: turnIm (5 * root) (erB - orB) (eiB - oiB)
                :: turnRe (6 * root) (erC - orC) (eiC - oiC)
                :: turnIm (6 * root) (erC - orC) (eiC - oiC)
                :: turnRe (7 * root) (erD - orD) (eiD - oiD)
                :: turnIm (7 * root) (erD - orD) (eiD - oiD)
                :: results
            )


{-| A complex number turned by one of `roots`: its real part, and its imaginary one.
-}
turnRe : Int -> Float -> Float -> Float
turnRe root re im =
    re * number root roots + im * number (root + 1) roots


turnIm : Int -> Float -> Float -> Float
turnIm root re im =
    im * number root roots - re * number (root + 1) roots


{-| The cosine and sine of each `rootCount`th of a circle.
-}
roots : FlatArray Float
roots =
    FlatArray.initialize (2 * rootCount)
        (\i ->
            if Bitwise.and i 1 == 0 then
                cos (2 * pi * toFloat (i // 2) / toFloat rootCount)

            else
                sin (2 * pi * toFloat (i // 2) / toFloat rootCount)
        )


{-| The most complex numbers there are to transform.
-}
rootCount : Int
rootCount =
    2048


sqrtHalf : Float
sqrtHalf =
    sqrt 0.5
