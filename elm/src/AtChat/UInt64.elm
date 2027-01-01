module AtChat.UInt64 exposing
    ( UInt16
    , UInt24
    , UInt64(..)
    , UInt72(..)
    , add
    , compare
    , compare72_64
    , decrement
    , divMod
    , divModFast
    , divModFloat
    , divModSlow
    , floorAnyPositiveFloat
    , getBit
    , increment
    , isSafe
    , isSafe72
    , isZero
    , limit24
    , limit48
    , max16
    , max24
    , maxSafeHighPart
    , maxValue
    , minCertainInteger
    , mul
    , mul64_64_72
    , risky72to64
    , riskyFloatTo64
    , setBit
    , shiftLeftBy
    , sub
    , sub72_64_72
    , toFloat
    , toFloat72
    , toString
    , zero
    )

import Bitwise


{-| 64-bit unsigned integer.

[`UInt64`](#UInt64) is represented internally as three unsigned integers:

  - `high`: 16-bit unsigned integer for bits 48 - 63
  - `mid`: 24-bit unsigned integer for bits 24 - 47
  - `low`: 24-bit unsigned integer for bits 0 - 23

-}
type UInt64
    = UInt64 ( UInt16, UInt24, UInt24 )


{-| Maximum possible [`UInt64`](#UInt64) value.

`2^64 - 1 = 18446744073709551615 = 0xFFFFFFFFFFFFFFFF`

    UInt64.maxValue
        |> UInt64.toString
        --> "18446744073709551615"

-}
maxValue : UInt64
maxValue =
    UInt64 ( max16, max24, max24 )


{-| Number `0`
-}
zero : UInt64
zero =
    UInt64 ( 0, 0, 0 )


{-| Convert [`UInt64`](#UInt64) to `Float`.

Conversion is exact for any value from `0` to [`maxSafe`](#maxSafe),
but above [`maxSafe`](#maxSafe) value is rounded if it can't be represented exactly as `Float`.


## Example

`9007199254740993` can't be represented exactly as `Float`,
so it's rounded to `9007199254740992`.

    UInt64.fromDecimal12s 9007 199254740993
        |> UInt64.toFloat
        --> 9007199254740992

-}
toFloat : UInt64 -> Float
toFloat (UInt64 ( high, mid, low )) =
    (Basics.toFloat high * limit24 + Basics.toFloat mid) * limit24 + Basics.toFloat low


{-| Convert [`UInt64`](#UInt64) to decimal `String`.

    UInt64.fromInt 0xFFFFFF
        |> UInt64.toString
        --> "16777215"

**Note:** See [Conversion - Digits](#conversion-digits) for more options
converting [`UInt64`](#UInt64) to`String`.

-}
toString : UInt64 -> String
toString x =
    -- `UInt64` is split to two parts
    -- > maxValue = 1844674407370|9551615
    -- > `divisor < 2^29` allows faster division
    -- > `lowDecimal < 2^24` fits within 24-bit `low` part
    -- > `highDecimal < 2^48` fits within 48-bit `mid/low` parts
    -- > `highDecimal < maxSafe` can be converted with `String.fromInt`
    let
        divisor =
            UInt64 ( 0, 0, 10000000 )

        ( highDecimal, lowDecimal ) =
            divMod x divisor

        highDecimalToDigits (UInt64 ( _, mid, low )) =
            String.fromInt <| low + limit24 * mid

        lowDecimalToDigits (UInt64 ( _, _, low )) =
            String.fromInt low
    in
    if isZero highDecimal then
        lowDecimalToDigits lowDecimal

    else
        highDecimalToDigits highDecimal
            ++ (String.padLeft 7 '0' <| lowDecimalToDigits lowDecimal)


{-| Addition with wrapping overflow.

    -- `123 + 456`
    UInt64.add (UInt64.fromInt 123) (UInt64.fromInt 456)
        |> UInt64.toString
        --> "579"

    -- `maxValue + 100`
    UInt64.add UInt64.maxValue (UInt64.fromInt 100)
        |> UInt64.toString
        --> "99"

-}
add : UInt64 -> UInt64 -> UInt64
add (UInt64 ( highA, midA, lowA )) (UInt64 ( highB, midB, lowB )) =
    let
        low =
            lowA + lowB

        mid =
            if low < limit24 then
                midA + midB

            else
                midA + midB + 1

        high =
            if mid < limit24 then
                highA + highB

            else
                highA + highB + 1
    in
    UInt64 ( Bitwise.and max16 high, Bitwise.and max24 mid, Bitwise.and max24 low )


{-| Decrement by one with wrapping overflow.

    -- `42 - 1`
    UInt64.decrement (UInt64.fromInt 42)
        |> UInt64.toString
        --> "41"

    -- `0 - 1`
    UInt64.decrement UInt64.zero
        |> UInt64.toHexString
        --> "FFFFFFFFFFFFFFFF"

-}
decrement : UInt64 -> UInt64
decrement (UInt64 ( high, mid, low )) =
    if low > 0 then
        UInt64 ( high, mid, low - 1 )

    else if mid > 0 then
        UInt64 ( high, mid - 1, max24 )

    else if high > 0 then
        UInt64 ( high - 1, max24, max24 )

    else
        maxValue


{-| Increment by one with wrapping overflow.

    -- `42 + 1`
    UInt64.increment (UInt64.fromInt 42)
        |> UInt64.toString
        --> "43"

    -- `maxValue + 1`
    UInt64.increment UInt64.maxValue
        |> UInt64.toString
        --> "0"

-}
increment : UInt64 -> UInt64
increment (UInt64 ( high, mid, low )) =
    if low < max24 then
        UInt64 ( high, mid, low + 1 )

    else if mid < max24 then
        UInt64 ( high, mid + 1, 0 )

    else if high < max16 then
        UInt64 ( high + 1, 0, 0 )

    else
        zero


{-| Multiplication with wrapping overflow.

    -- `1e9 * 1e9`
    UInt64.mul (UInt64.floor 1e9) (UInt64.floor 1e9)
        |> UInt64.toString
        --> "1000000000000000000"

    -- `(1e10 * 1e10) % 2^64`
    UInt64.mul (UInt64.floor 1e10) (UInt64.floor 1e10)
        |> UInt64.toString
        --> "7766279631452241920"

-}
mul : UInt64 -> UInt64 -> UInt64
mul (UInt64 ( highA, midA, lowA )) (UInt64 ( highB, midB, lowB )) =
    let
        lowFull =
            lowA * lowB

        lowCarry =
            Basics.floor <| Basics.toFloat lowFull / limit24

        low =
            lowFull - lowCarry * limit24

        midFull =
            lowCarry + lowA * midB + midA * lowB

        midCarry =
            Basics.floor <| Basics.toFloat midFull / limit24

        mid =
            midFull - midCarry * limit24

        high =
            Bitwise.and max16 (midCarry + lowA * highB + midA * midB + highA * lowB)
    in
    UInt64 ( high, mid, low )


{-| Subtraction with wrapping overflow.

    -- `456 - 123`
    UInt64.sub (UInt64.fromInt 456) (UInt64.fromInt 123)
        |> UInt64.toString
        --> "333"

    -- `0 - 0xFF`
    UInt64.sub UInt64.zero (UInt64.fromInt 0xFF)
        |> UInt64.toHexString
        --> "FFFFFFFFFFFFFF01"

-}
sub : UInt64 -> UInt64 -> UInt64
sub (UInt64 ( highA, midA, lowA )) (UInt64 ( highB, midB, lowB )) =
    let
        low =
            lowA - lowB

        mid =
            if low >= 0 then
                midA - midB

            else
                midA - midB - 1

        high =
            if mid >= 0 then
                highA - highB

            else
                highA - highB - 1
    in
    UInt64 ( Bitwise.and max16 high, Bitwise.and max24 mid, Bitwise.and max24 low )


{-| Integer division with modulo.

`divMod a b` is same as `( div a b, mod a b )` but faster.

  - If divisor is [`zero`](#zero), return `( zero, zero )`.


## Examples

    UInt64.divMod (UInt64.fromInt 1234) (UInt64.fromInt 100)
        |> Tuple.mapBoth UInt64.toFloat UInt64.toFloat
        --> ( 12, 34 )

    -- ( 0xFFFFFFFFFFFFFFFF / 1e10, 0xFFFFFFFFFFFFFFFF % 1e10 )
    UInt64.divMod UInt64.maxValue (UInt64.floor 1e10)
        |> Tuple.mapBoth UInt64.toFloat UInt64.toFloat
        --> ( 1844674407, 3709551615 )

-}
divMod : UInt64 -> UInt64 -> ( UInt64, UInt64 )
divMod dividend ((UInt64 ( divisorHigh, divisorMid, divisorLow )) as divisor) =
    if divisorMid <= 0x1F && divisorHigh == 0 then
        -- divisor < 2^29
        if divisorLow == 0 && divisorMid == 0 then
            ( zero, zero )

        else
            -- `divisor` can be at most 29 bits
            -- Limiting factor is that `highMidCarry * limit24 + dividendLow` <= `2 ^ 53 - 1`.
            let
                (UInt64 ( dividendHigh, dividendMid, dividendLow )) =
                    dividend

                dividendHighMid =
                    dividendHigh * limit24 + dividendMid

                divisorFloat =
                    toFloat divisor

                quotHighMid =
                    Basics.floor <| Basics.toFloat dividendHighMid / divisorFloat

                highMidCarry =
                    Basics.toFloat dividendHighMid - divisorFloat * Basics.toFloat quotHighMid

                highMidCarryWithLow =
                    highMidCarry * limit24 + Basics.toFloat dividendLow

                quotLow =
                    Basics.floor <| highMidCarryWithLow / divisorFloat

                quotHigh =
                    Basics.floor <| Basics.toFloat quotHighMid / limit24

                quotMid =
                    quotHighMid - quotHigh * limit24

                modMidLow =
                    highMidCarryWithLow - divisorFloat * Basics.toFloat quotLow

                modMid =
                    Basics.floor <| modMidLow / limit24

                modLow =
                    Basics.floor modMidLow - modMid * limit24
            in
            ( UInt64 ( quotHigh, quotMid, quotLow )
            , UInt64 ( 0, modMid, modLow )
            )

    else if isSafe dividend then
        -- dividend < 2^53 && divisor >= 2^29
        --
        -- !!! divisor can be outside safe range !!!
        -- --> quotInt  = 0
        -- --> modFloat = dividendFloat
        -- --> algorithm works correctly and returns ( zero, dividend )
        let
            dividendFloat =
                toFloat dividend

            divisorFloat =
                toFloat divisor

            quotInt =
                Basics.floor <| dividendFloat / divisorFloat

            quotHigh =
                Basics.floor <| Basics.toFloat quotInt / limit48

            quotMidLow =
                quotInt - limit48 * quotHigh

            quotMid =
                Basics.floor <| Basics.toFloat quotMidLow / limit24

            quotLow =
                quotMidLow - limit24 * quotMid

            modFloat =
                dividendFloat - divisorFloat * Basics.toFloat quotInt

            modHigh =
                Basics.floor <| modFloat / limit48

            modMidLow =
                modFloat - limit48 * Basics.toFloat modHigh

            modMid =
                Basics.floor <| modMidLow / limit24

            modLow =
                modMidLow - limit24 * Basics.toFloat modMid
        in
        ( UInt64 ( quotHigh, quotMid, quotLow )
        , UInt64 ( modHigh, modMid, Basics.floor modLow )
        )

    else
        -- dividend >= 2^53 && divisor >= 2^29
        case divModFast dividend divisor of
            Ok divMod_ ->
                divMod_

            Err _ ->
                -- IMPOSSIBLE: I believe this case is impossible to reach
                -- But in case the impossible happens, use the slow&simple algorithm.
                divModSlow dividend divisor


{-| Fast but complex algorithm for integer division with modulo.

  - If divisor is [`zero`](#zero), return `Ok ( zero, zero )`.
  - If impossible happens, return `Err error`.
      - This should never happen, but see [`divModSlow`](#divModSlow).

You should usually use [`divMod`](#divMod) instead because it will use
even faster algorithms when `dividend < 2^53` or `divisor < 2^29`,
and will fall back to [`divModFast`](#divModFast) otherwise.

So [`divModFast`](#divModFast) is faster than [`divMod`](#divMod) only when
`dividend >= 2^53 && divisor >= 2^29`.

-}
divModFast : UInt64 -> UInt64 -> Result String ( UInt64, UInt64 )
divModFast dividend divisor =
    -- !!! This is custom algorithm made up by myself from scratch !!!
    -- I'm surprised it actually seems to be working ... :D
    --
    -- Basic idea:
    --   STEP 1) calculate approximate division using floating point division
    --   STEP 2) analyze error of approximation and handle it
    --
    if isZero divisor then
        -- be consistent with other division algorithms
        Ok ( zero, zero )

    else
        let
            -- approximate divisor (exact if `isSafe divisor`)
            approxDivisor =
                toFloat divisor

            -- approximate division (exact if `isSafe dividend && isSafe divisor`)
            approxDiv =
                riskyFloatTo64 <| floorAnyPositiveFloat <| toFloat dividend / approxDivisor

            -- only 65 bits are actually needed, but implementing UInt72 is exactly as simple and fast as UInt65
            approxDivMultiplied72 : UInt72
            approxDivMultiplied72 =
                mul64_64_72 approxDiv divisor
        in
        -- compare `approxDiv` to `dividend / divisor`   <==>   compare `approxDiv * divisor` to `dividend`
        ------------------==============================
        case compare72_64 approxDivMultiplied72 dividend of
            --------------==============================
            EQ ->
                -- *** approxDivMultiplied72 == dividend ***
                -- approxDiv is exactly correct, which means modulo is zero
                Ok ( approxDiv, zero )

            LT ->
                -- *** approxDivMultiplied72 < dividend ***
                -- approxDiv is smaller than `dividend / divisor`. Then check the delta ...
                let
                    -- `dividend - approxDiv * divisor`, this could be the modulo ...
                    delta =
                        sub dividend (risky72to64 approxDivMultiplied72)
                in
                -- is `delta` small enough to be modulo ?
                -------------=============
                case compare delta divisor of
                    ---------=============
                    LT ->
                        -- *** delta < divisor ***
                        -- delta is small enough to be modulo, so we have the answer
                        Ok ( approxDiv, delta )

                    EQ ->
                        -- *** delta == divisor ***
                        -- modulo can't equal divisor, but this means `approxDiv` is just 1 too small and real modulo is zero
                        Ok ( increment approxDiv, zero )

                    GT ->
                        -- *** delta > divisor ***
                        -- delta is too large to be modulo, so `approxDiv` is far too small
                        let
                            -- add `delta / approxDivisor` to `approxDiv` to create new approximation
                            secondApproxDiv =
                                add
                                    approxDiv
                                    (riskyFloatTo64 <| floorAnyPositiveFloat <| toFloat delta / approxDivisor)

                            secondApproxDivMultiplied =
                                mul secondApproxDiv divisor
                        in
                        -- compare `secondApproxDiv` to `dividend / divisor`
                        -------------==================================
                        case compare secondApproxDivMultiplied dividend of
                            ---------==================================
                            EQ ->
                                -- *** secondApproxDivMultiplied == dividend ***
                                -- secondApproxDiv is exactly correct, which means modulo is zero
                                Ok ( secondApproxDiv, zero )

                            LT ->
                                -- *** secondApproxDivMultiplied < dividend ***
                                -- secondApproxDiv is smaller than `dividend / divisor`. Then check the delta ...
                                let
                                    -- `dividend - approxDiv * divisor`, this could be the modulo ...
                                    secondDelta =
                                        sub dividend secondApproxDivMultiplied
                                in
                                -- is `secondDelta` small enough to be modulo ?
                                -------------===================
                                case compare secondDelta divisor of
                                    ---------===================
                                    LT ->
                                        -- *** secondDelta < divisor ***
                                        -- secondDelta is small enough to be modulo, so we have the answer
                                        Ok ( secondApproxDiv, secondDelta )

                                    _ ->
                                        -- *** secondDelta >= divisor ***
                                        -- IMPOSSIBLE: I believe this case is impossible to reach
                                        Err "IMPOSSIBLE: secondDelta >= divisor"

                            GT ->
                                -- *** secondApproxDivMultiplied > dividend ***
                                -- IMPOSSIBLE: I believe this case is impossible to reach
                                Err "IMPOSSIBLE: secondApproxDivMultiplied > dividend"

            GT ->
                -- *** approxDivMultiplied72 > dividend ***
                -- approxDiv is larger than `dividend / divisor`
                -- This means that approxDiv will need fixing, no matter how large delta72 is. Then check the delta72 ...
                let
                    delta72 : UInt72
                    delta72 =
                        sub72_64_72 approxDivMultiplied72 dividend
                in
                -- is `delta72` small enough to be modulo ?
                ------------------===============
                case compare72_64 delta72 divisor of
                    --------------===============
                    LT ->
                        -- *** delta72 < divisor ***
                        -- delta72 is small enough to be modulo. This means `approxDiv` is just 1 too large,
                        --   so fix `approxDiv` and calculate correct modulo
                        Ok ( decrement approxDiv, sub divisor (risky72to64 delta72) )

                    EQ ->
                        -- *** delta72 == divisor ***
                        -- modulo can't equal divisor, but this means `approxDiv` is just 1 too large and real modulo is zero
                        -- NOTE: I've only seen this case being used with small divisors.
                        --       Largest divisor seen so far is 1923 with `UInt64.maxValue / 1923`.
                        Ok ( decrement approxDiv, zero )

                    GT ->
                        -- *** delta72 > divisor ***
                        -- delta72 is too large to be modulo, so `approxDiv` is far too large
                        -- NOTE: I've only seen this case being used with small divisors.
                        --       Largest divisor seen so far is 972 with `UInt64.maxValue / 972`.
                        -- ==> I'll limit this logic to `isSafe` values, so exact integer-Float math can be used for speed
                        if isSafe72 delta72 then
                            let
                                -- split `delta72` to div/mod pair
                                -- Since here `divisor < delta72 <= maxSafeAsFloat`, it follows that `approxDivisor` is exact
                                ( deltaDiv, deltaMod ) =
                                    divModFloat (toFloat72 delta72) approxDivisor
                            in
                            if deltaMod == 0 then
                                -- modulo is zero, so only `approxDiv` needs fixing
                                Ok ( sub approxDiv (riskyFloatTo64 deltaDiv), zero )

                            else
                                -- modulo is non-zero, so both `approxDiv` and modulo needs fixing
                                Ok
                                    ( sub approxDiv (riskyFloatTo64 <| deltaDiv + 1)
                                    , riskyFloatTo64 <| approxDivisor - deltaMod
                                    )

                        else
                            -- IMPOSSIBLE: I believe this case is impossible to reach
                            Err "IMPOSSIBLE: approxDivMultiplied72 > dividend && not (isSafe72 delta72)"


{-| Simple but slow [long division][LD]🢅 algorithm for integer division with modulo.

  - If divisor is [`zero`](#zero), return `( zero, zero )`.

Intended use cases:

  - Benchmarking against other algorithms.
  - Used as fallback algorithm with [`divModFast`](#divModFast),
    in case it returns `Err`. Which should never happen.

[LD]: https://en.wikipedia.org/wiki/Division_algorithm#Long_division

-}
divModSlow : UInt64 -> UInt64 -> ( UInt64, UInt64 )
divModSlow dividend divisor =
    if isZero divisor then
        ( zero, zero )

    else
        List.foldl
            (\n ( div_, mod_ ) ->
                let
                    newMod =
                        setBit 0 (getBit n dividend) <| shiftLeftBy 1 mod_
                in
                if compare newMod divisor /= LT then
                    ( setBit n 1 div_, sub newMod divisor )

                else
                    ( div_, newMod )
            )
            ( zero, zero )
            -- I could pre-create this list, but this algorithm is meant to be
            -- the simple 100% correct one with no possibility of error.
            (List.reverse <| List.range 0 63)


{-| Return a bit.

  - `bitNumber`: `0 <= x <= 63`, least significant bit is `0`

See [argument handling](#argument-handling).

    UInt64.one
        |> UInt64.getBit 0
        --> 1

-}
getBit : Int -> UInt64 -> Int
getBit givenBitNumber (UInt64 ( high, mid, low )) =
    let
        bitNumber =
            Bitwise.and 0x3F givenBitNumber
    in
    if bitNumber < 24 then
        Bitwise.and 1 <| Bitwise.shiftRightZfBy bitNumber low

    else if bitNumber < 48 then
        Bitwise.and 1 <| Bitwise.shiftRightZfBy (bitNumber - 24) mid

    else
        -- bitNumber < 64
        Bitwise.and 1 <| Bitwise.shiftRightZfBy (bitNumber - 48) high


{-| Set a bit to given value.

  - `bitNumber`: `0 <= x <= 63`, least significant bit is `0`
  - `bitValue`: new value, either `0` or `1`

See [argument handling](#argument-handling).

    UInt64.zero
        |> UInt64.setBit 30 1
        |> UInt64.toHexString
        --> "0000000040000000"

-}
setBit : Int -> Int -> UInt64 -> UInt64
setBit givenBitNumber givenBitValue (UInt64 ( high, mid, low )) =
    let
        bitNumber =
            Bitwise.and 0x3F givenBitNumber

        bitValue =
            Bitwise.and 0x01 givenBitValue
    in
    if bitNumber < 24 then
        if bitValue == 0 then
            UInt64 ( high, mid, Bitwise.and low <| Bitwise.complement <| Bitwise.shiftLeftBy bitNumber 1 )

        else
            UInt64 ( high, mid, Bitwise.or low <| Bitwise.shiftLeftBy bitNumber 1 )

    else if bitNumber < 48 then
        if bitValue == 0 then
            UInt64 ( high, Bitwise.and mid <| Bitwise.complement <| Bitwise.shiftLeftBy (bitNumber - 24) 1, low )

        else
            UInt64 ( high, Bitwise.or mid <| Bitwise.shiftLeftBy (bitNumber - 24) 1, low )

    else if bitValue == 0 then
        -- bitNumber < 64
        UInt64 ( Bitwise.and high <| Bitwise.complement <| Bitwise.shiftLeftBy (bitNumber - 48) 1, mid, low )

    else
        -- bitNumber < 64
        UInt64 ( Bitwise.or high <| Bitwise.shiftLeftBy (bitNumber - 48) 1, mid, low )


{-| Bitwise shift left, filling with zeroes from right.

  - `shift`: `0 <= x <= 63`

See [argument handling](#argument-handling).

    UInt64.fromInt32s 0x11223344 0xAABBCCDD
        |> UInt64.shiftLeftBy 20
        |> UInt64.toHexString
        --> "344AABBCCDD00000"

-}
shiftLeftBy : Int -> UInt64 -> UInt64
shiftLeftBy givenShift (UInt64 ( high, mid, low )) =
    let
        n =
            Bitwise.and 0x3F givenShift
    in
    --  0: HHHH MMMMMM LLLLLL
    -- 24: MMMM LLLLLL 000000
    -- 48: LLLL 000000 000000
    if n < 24 then
        UInt64
            ( Bitwise.and max16 <| Bitwise.or (Bitwise.shiftLeftBy n high) (Bitwise.shiftRightZfBy (24 - n) mid)
            , Bitwise.and max24 <| Bitwise.or (Bitwise.shiftLeftBy n mid) (Bitwise.shiftRightZfBy (24 - n) low)
            , Bitwise.and max24 <| Bitwise.shiftLeftBy n low
            )

    else if n < 48 then
        UInt64
            ( Bitwise.and max16 <| Bitwise.or (Bitwise.shiftLeftBy (n - 24) mid) (Bitwise.shiftRightZfBy (48 - n) low)
            , Bitwise.and max24 <| Bitwise.shiftLeftBy (n - 24) low
            , 0
            )

    else
        -- n < 64
        UInt64
            ( Bitwise.and max16 <| Bitwise.shiftLeftBy (n - 48) low
            , 0
            , 0
            )


{-| Compare two [`UInt64`](#UInt64):s.

    UInt64.compare UInt64.zero UInt64.one
        --> LT

-}
compare : UInt64 -> UInt64 -> Basics.Order
compare (UInt64 ( highA, midA, lowA )) (UInt64 ( highB, midB, lowB )) =
    case Basics.compare highA highB of
        EQ ->
            case Basics.compare midA midB of
                EQ ->
                    Basics.compare lowA lowB

                midNotEq ->
                    midNotEq

        highNotEq ->
            highNotEq


{-| Return `True` if argument is safe integer.

A safe integer is an integer that

  - can be represented exacly as `Float` and
  - no other integer is rounded to as `Float`.

Unsigned integers from `0` to [`maxSafe`](#maxSafe) are safe integers.


## Example

For example `2^53` is not a safe integer.
While it can be represented exactly as `Float`,
there exists another integer `2^53 + 1` which is rounded to `2^53`:

    -- 2^53 + 1 (9007199254740993) is rounded to
    -- 2^53     (9007199254740992) when converted to Float
    UInt64.fromDecimal12s 9007 199254740993
        |> UInt64.toFloat
        --> 9007199254740992

    UInt64.fromDecimal12s 9007 199254740993
        |> UInt64.isSafe
        --> False

This happens because `2^53 + 1` can't be represented exactly as `Float`,
so it is rounded to another integer.

-}
isSafe : UInt64 -> Bool
isSafe (UInt64 ( high, _, _ )) =
    high <= maxSafeHighPart


{-| Return `True` if argument is [`zero`](#zero).

This is same as `(==)`[`zero`](#zero) but much faster.

**Note:** See [Performance Optimization][PO]🢅 for discussion about speed of `==` in Elm 0.19.1.

[PO]: https://discourse.elm-lang.org/t/performance-optimization/5105

-}
isZero : UInt64 -> Bool
isZero (UInt64 ( high, mid, low )) =
    low == 0 && mid == 0 && high == 0


type alias UInt16 =
    Int


type alias UInt24 =
    Int


{-| Internal type that uses 24 bits also for high-part.

So far I've only needed up to 65 bits,
but implementing 65 or 72 is equally fast,
and 72 is actually a bit simpler.

-}
type UInt72
    = UInt72 ( UInt24, UInt24, UInt24 )


limit24 : number
limit24 =
    0x01000000


limit48 : number
limit48 =
    0x0001000000000000


max16 : number
max16 =
    0xFFFF


max24 : number
max24 =
    0x00FFFFFF


{-| Minimum value known for certain to be an integer, and so doesn't need to use `Basics.floor`.

`2 ^ 52 = 4503599627370496`

-}
minCertainInteger : Float
minCertainInteger =
    4503599627370496.0


{-| Maximum value of `high` part of UInt64/UInt72 within safe integer range
-}
maxSafeHighPart : Int
maxSafeHighPart =
    0x1F


{-| Copied from SafeInt.Unchecked.divMod
-}
divModFloat : Float -> Float -> ( Float, Float )
divModFloat a b =
    let
        div_ =
            Basics.toFloat <| Basics.floor <| a / b
    in
    ( div_, a - b * div_ )


floorAnyPositiveFloat : Float -> Float
floorAnyPositiveFloat x =
    if x >= minCertainInteger then
        x

    else
        Basics.toFloat <| Basics.floor x


{-| Float must be unsigned integer within safe range.
-}
riskyFloatTo64 : Float -> UInt64
riskyFloatTo64 x =
    let
        highMid =
            Basics.floor <| x / limit24

        low =
            Basics.floor x - highMid * limit24

        high =
            Basics.floor <| Basics.toFloat highMid / limit24

        mid =
            highMid - high * limit24
    in
    UInt64 ( high, mid, low )


compare72_64 : UInt72 -> UInt64 -> Basics.Order
compare72_64 (UInt72 ( highA, midA, lowA )) (UInt64 ( highB, midB, lowB )) =
    case Basics.compare highA highB of
        EQ ->
            case Basics.compare midA midB of
                EQ ->
                    Basics.compare lowA lowB

                midNotEq ->
                    midNotEq

        highNotEq ->
            highNotEq


isSafe72 : UInt72 -> Bool
isSafe72 (UInt72 ( high, _, _ )) =
    high <= maxSafeHighPart


mul64_64_72 : UInt64 -> UInt64 -> UInt72
mul64_64_72 (UInt64 ( highA, midA, lowA )) (UInt64 ( highB, midB, lowB )) =
    let
        lowFull =
            lowA * lowB

        lowCarry =
            Basics.floor <| Basics.toFloat lowFull / limit24

        low =
            lowFull - lowCarry * limit24

        midFull =
            lowCarry + lowA * midB + midA * lowB

        midCarry =
            Basics.floor <| Basics.toFloat midFull / limit24

        mid =
            midFull - midCarry * limit24

        high =
            Bitwise.and max24 (midCarry + lowA * highB + midA * midB + highA * lowB)
    in
    UInt72 ( high, mid, low )


{-| Use only when UInt72 is known to be < 2^64
-}
risky72to64 : UInt72 -> UInt64
risky72to64 (UInt72 tuple) =
    UInt64 tuple


sub72_64_72 : UInt72 -> UInt64 -> UInt72
sub72_64_72 (UInt72 ( highA, midA, lowA )) (UInt64 ( highB, midB, lowB )) =
    let
        low =
            lowA - lowB

        mid =
            if low >= 0 then
                midA - midB

            else
                midA - midB - 1

        high =
            if mid >= 0 then
                highA - highB

            else
                highA - highB - 1
    in
    UInt72 ( Bitwise.and max24 high, Bitwise.and max24 mid, Bitwise.and max24 low )


toFloat72 : UInt72 -> Float
toFloat72 (UInt72 ( high, mid, low )) =
    (Basics.toFloat high * limit24 + Basics.toFloat mid) * limit24 + Basics.toFloat low
