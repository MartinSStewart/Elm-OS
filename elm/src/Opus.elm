module Opus exposing
    ( Decoder, init, decode
    , Allocation, allocationFor, at, atF, band, bits2pulses, bitexactCos, bitexactLog2tan
    , cacheAt, caps, computeQn, eMeans, energyModel, fitPulses, forwardMdct, fracMul16, getI, getPulses, ilog, logN, over, overlap, pow2, pulses2bits, rotateForward, tellFrac, u
    )

{-| Decodes Opus (RFC 6716) packets into sound, as at-chat's calls send them: mono, 48 kHz.

A port of libopus 1.5.2's float decoder (BSD licence, see THIRD_PARTY.md), cut down to what one
channel needs. Only its CELT mode is done so far: a packet of the SILK or hybrid modes, which
speech can give, decodes to silence of the right length.

Each packet also depends on the ones before it, so they must be given in order to one `Decoder`.

@docs Decoder, init, decode


# For Opus/Encoder.elm

@docs Allocation, allocationFor, at, atF, band, bits2pulses, bitexactCos, bitexactLog2tan
@docs cacheAt, caps, computeQn, eMeans, energyModel, fitPulses, forwardMdct, fracMul16, getI, getPulses, ilog, logN, over, overlap, pow2, pulses2bits, rotateForward, tellFrac, u

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import FlatArray exposing (FlatArray)



-- THE DECODER


{-| What the next packet needs from the ones before it.
-}
type alias Decoder =
    { -- The last 2048 samples made, and the 120 the next frame overlaps.
      history : Array Float
    , -- Each band's energy (log2 of its amplitude), and the last two frames'.
      bandEnergy : Array Float
    , lastEnergy : Array Float
    , lastEnergy2 : Array Float
    , postfilterPeriod : Int
    , postfilterGain : Float
    , postfilterTapset : Int
    , postfilterPeriodOld : Int
    , postfilterGainOld : Float
    , postfilterTapsetOld : Int
    , deemphasis : Float
    , seed : Int
    }


init : Decoder
init =
    { history = Array.repeat (historySize + overlap) 0
    , bandEnergy = Array.repeat bandCount 0
    , lastEnergy = Array.repeat bandCount -28
    , lastEnergy2 = Array.repeat bandCount -28
    , postfilterPeriod = 0
    , postfilterGain = 0
    , postfilterTapset = 0
    , postfilterPeriodOld = 0
    , postfilterGainOld = 0
    , postfilterTapsetOld = 0
    , deemphasis = 0
    , seed = 0
    }


historySize : Int
historySize =
    2048


overlap : Int
overlap =
    120


bandCount : Int
bandCount =
    21


{-| A packet's samples, 48000 a second, from -1 to 1.
-}
decode : Bytes -> Decoder -> ( List Float, Decoder )
decode packet decoder =
    let
        bytes : FlatArray Int
        bytes =
            FlatArray.fromList (byteList packet)
    in
    case FlatArray.get 0 bytes of
        Just toc ->
            let
                config : Int
                config =
                    Bitwise.shiftRightBy 3 toc

                frameSize : Int
                frameSize =
                    frameSizeOf config

                frames : List ( Int, Int )
                frames =
                    framesOf (Bitwise.and toc 3) bytes
            in
            if config >= 16 && Bitwise.and toc 4 == 0 then
                List.foldl
                    (\( start, length ) ( samples, state ) ->
                        let
                            ( more, next ) =
                                decodeFrame
                                    (lmOf frameSize)
                                    (endBandOf config)
                                    (FlatArray.slice start (start + length) bytes)
                                    state
                        in
                        ( samples ++ more, next )
                    )
                    ( [], decoder )
                    frames

            else
                -- SILK, hybrid, or two channels: not decoded yet.
                ( List.repeat (frameSize * List.length frames) 0, decoder )

        Nothing ->
            ( [], decoder )


byteList : Bytes -> List Int
byteList bytes =
    Bytes.Decode.decode
        (Bytes.Decode.loop ( Bytes.width bytes, [] )
            (\( left, done ) ->
                if left <= 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse done))

                else
                    Bytes.Decode.map (\byte -> Bytes.Decode.Loop ( left - 1, byte :: done )) Bytes.Decode.unsignedInt8
            )
        )
        bytes
        |> Maybe.withDefault []


{-| Samples in a frame of this configuration (the table in RFC 6716, 3.1).
-}
frameSizeOf : Int -> Int
frameSizeOf config =
    if config < 12 then
        case modBy 4 config of
            0 ->
                480

            1 ->
                960

            2 ->
                1920

            _ ->
                2880

    else if config < 16 then
        480 * (modBy 2 config + 1)

    else
        Bitwise.shiftLeftBy (modBy 4 config) 120


lmOf : Int -> Int
lmOf frameSize =
    if frameSize >= 960 then
        3

    else if frameSize >= 480 then
        2

    else if frameSize >= 240 then
        1

    else
        0


{-| The last band a CELT frame of this bandwidth codes.
-}
endBandOf : Int -> Int
endBandOf config =
    case (config - 16) // 4 of
        0 ->
            13

        1 ->
            17

        2 ->
            19

        _ ->
            21


{-| Where each frame of a packet starts, and how long it is (RFC 6716, 3.2).
-}
framesOf : Int -> FlatArray Int -> List ( Int, Int )
framesOf code bytes =
    let
        length : Int
        length =
            FlatArray.length bytes

        byteAt : Int -> Int
        byteAt i =
            FlatArray.get i bytes |> Maybe.withDefault 0

        -- A frame's length in one or two bytes, and how many bytes that took.
        sizeAt : Int -> ( Int, Int )
        sizeAt i =
            if byteAt i < 252 then
                ( byteAt i, 1 )

            else
                ( byteAt i + 4 * byteAt (i + 1), 2 )
    in
    case code of
        0 ->
            [ ( 1, length - 1 ) ]

        1 ->
            [ ( 1, (length - 1) // 2 ), ( 1 + (length - 1) // 2, (length - 1) // 2 ) ]

        2 ->
            let
                ( first, used ) =
                    sizeAt 1
            in
            [ ( 1 + used, first ), ( 1 + used + first, length - 1 - used - first ) ]

        _ ->
            let
                count : Int
                count =
                    Bitwise.and (byteAt 1) 63

                -- Padding: each 255 means 254 bytes and another padding byte.
                ( padding, afterPadding ) =
                    if Bitwise.and (byteAt 1) 64 == 0 then
                        ( 0, 2 )

                    else
                        List.foldl
                            (\_ ( total, i, going ) ->
                                if going && i < length then
                                    if byteAt i == 255 then
                                        ( total + 254, i + 1, True )

                                    else
                                        ( total + byteAt i, i + 1, False )

                                else
                                    ( total, i, False )
                            )
                            ( 0, 2, True )
                            (List.range 1 length)
                            |> (\( total, i, _ ) -> ( total, i ))
            in
            if Bitwise.and (byteAt 1) 128 == 0 then
                let
                    each : Int
                    each =
                        (length - afterPadding - padding) // max 1 count
                in
                List.map (\k -> ( afterPadding + k * each, each )) (List.range 0 (count - 1))

            else
                let
                    ( sizes, headerEnd ) =
                        List.foldl
                            (\_ ( done, i ) ->
                                let
                                    ( size, used ) =
                                        sizeAt i
                                in
                                ( size :: done, i + used )
                            )
                            ( [], afterPadding )
                            (List.range 1 (count - 1))

                    lastSize : Int
                    lastSize =
                        length - padding - headerEnd - List.sum sizes
                in
                List.foldl
                    (\size ( done, start ) -> ( ( start, size ) :: done, start + size ))
                    ( [], headerEnd )
                    (List.reverse sizes ++ [ lastSize ])
                    |> Tuple.first
                    |> List.reverse



-- THE RANGE DECODER (entdec.c)


type alias Ec =
    { bytes : FlatArray Int
    , storage : Int
    , offs : Int
    , endOffs : Int
    , endWindow : Int
    , endBits : Int
    , totalBits : Int
    , rng : Int
    , val : Int
    , rem : Int
    , ext : Int
    }


{-| Division that rounds down, for numbers too big for Bitwise (which is 32 bits in JavaScript).
-}
over : Int -> Int -> Int
over a b =
    floor (toFloat a / toFloat b)


pow2 : Int -> Int
pow2 n =
    2 ^ n


ecInit : FlatArray Int -> Ec
ecInit bytes =
    let
        first : Int
        first =
            FlatArray.get 0 bytes |> Maybe.withDefault 0
    in
    ecNormalize
        { bytes = bytes
        , storage = FlatArray.length bytes
        , offs = 1
        , endOffs = 0
        , endWindow = 0
        , endBits = 0
        , totalBits = 9
        , rng = 128
        , val = 127 - Bitwise.shiftRightBy 1 first
        , rem = first
        , ext = 0
        }


ecNormalize : Ec -> Ec
ecNormalize ec =
    -- The range never goes below 2^23 for more than 4 bytes in a row.
    List.foldl
        (\_ e ->
            if e.rng <= 8388608 then
                let
                    next : Int
                    next =
                        if e.offs < e.storage then
                            FlatArray.get e.offs e.bytes |> Maybe.withDefault 0

                        else
                            0

                    sym : Int
                    sym =
                        Bitwise.shiftRightBy 1 (e.rem * 256 + next)
                in
                { e
                    | totalBits = e.totalBits + 8
                    , rng = e.rng * 256
                    , rem = next
                    , offs = e.offs + 1
                    , val = modBy 2147483648 (e.val * 256 + (255 - Bitwise.and sym 255))
                }

            else
                e
        )
        ec
        [ 1, 2, 3, 4 ]


ilog : Int -> Int
ilog v =
    ilogHelp 40 v 0


ilogHelp : Int -> Int -> Int -> Int
ilogHelp steps v bits =
    if steps <= 0 || v <= 0 then
        bits

    else
        ilogHelp (steps - 1) (over v 2) (bits + 1)


ecTell : Ec -> Int
ecTell ec =
    ec.totalBits - ilog ec.rng


ecTellFrac : Ec -> Int
ecTellFrac ec =
    tellFrac ec.totalBits ec.rng


{-| Eighths of bits used so far, from the bits put in or taken out and the range.
-}
tellFrac : Int -> Int -> Int
tellFrac totalBits rng =
    let
        l : Int
        l =
            ilog rng

        r : Int
        r =
            over rng (pow2 (l - 16))

        b : Int
        b =
            Bitwise.shiftRightBy 12 r - 8

        correction : Int
        correction =
            FlatArray.get b tellCorrection |> Maybe.withDefault 65535
    in
    totalBits
        * 8
        - (l
            * 8
            + b
            + (if r > correction then
                1

               else
                0
              )
          )


tellCorrection : FlatArray Int
tellCorrection =
    FlatArray.fromList [ 35733, 38967, 42495, 46340, 50535, 55109, 60097, 65535 ]


decodeEc : Int -> Ec -> ( Int, Ec )
decodeEc ft ec =
    let
        ext : Int
        ext =
            over ec.rng ft

        s : Int
        s =
            over ec.val ext
    in
    ( ft - min (s + 1) ft, { ec | ext = ext } )


ecUpdate : Int -> Int -> Int -> Ec -> Ec
ecUpdate fl fh ft ec =
    let
        s : Int
        s =
            ec.ext * (ft - fh)
    in
    ecNormalize
        { ec
            | val = ec.val - s
            , rng =
                if fl > 0 then
                    ec.ext * (fh - fl)

                else
                    ec.rng - s
        }


ecBitLogp : Int -> Ec -> ( Bool, Ec )
ecBitLogp logp ec =
    let
        s : Int
        s =
            over ec.rng (pow2 logp)
    in
    if ec.val < s then
        ( True, ecNormalize { ec | rng = s } )

    else
        ( False, ecNormalize { ec | val = ec.val - s, rng = ec.rng - s } )


ecBit : Int -> Ec -> ( Int, Ec )
ecBit logp ec =
    ecBitLogp logp ec |> Tuple.mapFirst boolToInt


boolToInt : Bool -> Int
boolToInt b =
    if b then
        1

    else
        0


ecIcdf : List Int -> Int -> Ec -> ( Int, Ec )
ecIcdf icdf ftb ec =
    let
        ( symbol, low, high ) =
            icdfFind (over ec.rng (pow2 ftb)) ec.val ec.rng 0 icdf
    in
    ( symbol, ecNormalize { ec | val = ec.val - high, rng = low - high } )


{-| The first symbol whose part of the range has the value in it, and that part's top and bottom.
-}
icdfFind : Int -> Int -> Int -> Int -> List Int -> ( Int, Int, Int )
icdfFind r value top k icdf =
    case icdf of
        p :: rest ->
            if value < r * p then
                icdfFind r value (r * p) (k + 1) rest

            else
                ( k, top, r * p )

        [] ->
            ( k, top, 0 )


ecBits : Int -> Ec -> ( Int, Ec )
ecBits bits ec =
    let
        filled : Ec
        filled =
            if ec.endBits < bits then
                List.foldl
                    (\_ e ->
                        if e.endBits <= 24 then
                            let
                                byte : Int
                                byte =
                                    if e.endOffs < e.storage then
                                        FlatArray.get (e.storage - e.endOffs - 1) e.bytes |> Maybe.withDefault 0

                                    else
                                        0
                            in
                            { e
                                | endWindow = e.endWindow + byte * pow2 e.endBits
                                , endBits = e.endBits + 8
                                , endOffs = e.endOffs + 1
                            }

                        else
                            e
                    )
                    ec
                    [ 1, 2, 3, 4 ]

            else
                ec
    in
    ( modBy (pow2 bits) filled.endWindow
    , { filled
        | endWindow = over filled.endWindow (pow2 bits)
        , endBits = filled.endBits - bits
        , totalBits = filled.totalBits + bits
      }
    )


ecUint : Int -> Ec -> ( Int, Ec )
ecUint ftIn ec =
    let
        ft : Int
        ft =
            ftIn - 1

        ftb : Int
        ftb =
            ilog ft
    in
    if ftb > 8 then
        let
            shift : Int
            shift =
                ftb - 8

            ft2 : Int
            ft2 =
                over ft (pow2 shift) + 1

            ( s, ec2 ) =
                decodeEc ft2 ec

            ( low, ec3 ) =
                ecBits shift (ecUpdate s (s + 1) ft2 ec2)

            t : Int
            t =
                s * pow2 shift + low
        in
        ( min t ft, ec3 )

    else
        let
            ( s, ec2 ) =
                decodeEc ftIn ec
        in
        ( s, ecUpdate s (s + 1) ftIn ec2 )


decodeLaplace : Int -> Int -> Ec -> ( Int, Ec )
decodeLaplace fs0 decay ec =
    let
        ( fm, ec2 ) =
            decodeEcBin 15 ec
    in
    if fm < fs0 then
        ( 0, ecUpdate 0 (min fs0 32768) 32768 ec2 )

    else
        let
            fs1 : Int
            fs1 =
                Bitwise.shiftRightBy 15 ((32768 - 32 - fs0) * (16384 - decay)) + 1

            -- The decaying part of the distribution.
            ( val1, fl1, fsAfter ) =
                laplaceDecay 16384 fm decay ( 1, fs0, fs1 )

            ( val2, fl2 ) =
                if fsAfter <= 1 then
                    let
                        di : Int
                        di =
                            Bitwise.shiftRightBy 1 (fm - fl1)
                    in
                    ( val1 + di, fl1 + 2 * di )

                else
                    ( val1, fl1 )
        in
        if fm < fl2 + fsAfter then
            ( -val2, ecUpdate fl2 (min (fl2 + fsAfter) 32768) 32768 ec2 )

        else
            ( val2, ecUpdate (fl2 + fsAfter) (min (fl2 + 2 * fsAfter) 32768) 32768 ec2 )


laplaceDecay : Int -> Int -> Int -> ( Int, Int, Int ) -> ( Int, Int, Int )
laplaceDecay steps fm decay ( val, fl, fs ) =
    if steps > 0 && fs > 1 && fm >= fl + 2 * fs then
        laplaceDecay (steps - 1) fm decay ( val + 1, fl + 2 * fs, Bitwise.shiftRightBy 15 ((2 * fs - 2) * decay) + 1 )

    else
        ( val, fl, fs )


decodeEcBin : Int -> Ec -> ( Int, Ec )
decodeEcBin bits ec =
    let
        ext : Int
        ext =
            over ec.rng (pow2 bits)

        s : Int
        s =
            over ec.val ext
    in
    ( pow2 bits - min (s + 1) (pow2 bits), { ec | ext = ext } )



-- TABLES (modes.c, static_modes_float.h, quant_bands.c, celt.c)


at : Int -> FlatArray Int -> Int
at i array =
    FlatArray.get i array |> Maybe.withDefault 0


atF : Int -> Array Float -> Float
atF i array =
    Array.get i array |> Maybe.withDefault 0


eBands : FlatArray Int
eBands =
    FlatArray.fromList [ 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 12, 14, 16, 20, 24, 28, 34, 40, 48, 60, 78, 100 ]


band : Int -> Int
band i =
    at i eBands


bandWidth : Int -> Int
bandWidth i =
    band (i + 1) - band i


logN : FlatArray Int
logN =
    FlatArray.fromList [ 0, 0, 0, 0, 0, 0, 0, 0, 8, 8, 8, 8, 16, 16, 16, 21, 21, 24, 29, 34, 36 ]


eMeans : FlatArray Float
eMeans =
    FlatArray.fromList
        [ 6.4375
        , 6.25
        , 5.75
        , 5.3125
        , 5.0625
        , 4.8125
        , 4.5
        , 4.375
        , 4.875
        , 4.6875
        , 4.5625
        , 4.4375
        , 4.875
        , 4.625
        , 4.3125
        , 4.5
        , 4.375
        , 4.625
        , 4.75
        , 4.4375
        , 3.75
        ]


tfSelect : FlatArray Int
tfSelect =
    FlatArray.fromList
        [ 0, -1, 0, -1, 0, -1, 0, -1, 0, -1, 0, -2, 1, 0, 1, -1, 0, -2, 0, -3, 2, 0, 1, -1, 0, -2, 0, -3, 3, 0, 1, -1 ]


window : FlatArray Float
window =
    FlatArray.initialize overlap
        (\i ->
            let
                x : Float
                x =
                    sin (0.5 * pi * (toFloat i + 0.5) / toFloat overlap)
            in
            sin (0.5 * pi * x * x)
        )


orderY : FlatArray Int
orderY =
    FlatArray.fromList
        [ 1, 0, 3, 0, 2, 1, 7, 0, 4, 3, 6, 1, 5, 2, 15, 0, 8, 7, 12, 3, 11, 4, 14, 1, 9, 6, 13, 2, 10, 5 ]


cacheIndex : FlatArray Int
cacheIndex =
    FlatArray.fromList
        [ -1
        , -1
        , -1
        , -1
        , -1
        , -1
        , -1
        , -1
        , 0
        , 0
        , 0
        , 0
        , 41
        , 41
        , 41
        , 82
        , 82
        , 123
        , 164
        , 200
        , 222
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 41
        , 41
        , 41
        , 41
        , 123
        , 123
        , 123
        , 164
        , 164
        , 240
        , 266
        , 283
        , 295
        , 41
        , 41
        , 41
        , 41
        , 41
        , 41
        , 41
        , 41
        , 123
        , 123
        , 123
        , 123
        , 240
        , 240
        , 240
        , 266
        , 266
        , 305
        , 318
        , 328
        , 336
        , 123
        , 123
        , 123
        , 123
        , 123
        , 123
        , 123
        , 123
        , 240
        , 240
        , 240
        , 240
        , 305
        , 305
        , 305
        , 318
        , 318
        , 343
        , 351
        , 358
        , 364
        , 240
        , 240
        , 240
        , 240
        , 240
        , 240
        , 240
        , 240
        , 305
        , 305
        , 305
        , 305
        , 343
        , 343
        , 343
        , 351
        , 351
        , 370
        , 376
        , 382
        , 387
        ]


cacheBits : FlatArray Int
cacheBits =
    FlatArray.fromList
        [ 40
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 7
        , 40
        , 15
        , 23
        , 28
        , 31
        , 34
        , 36
        , 38
        , 39
        , 41
        , 42
        , 43
        , 44
        , 45
        , 46
        , 47
        , 47
        , 49
        , 50
        , 51
        , 52
        , 53
        , 54
        , 55
        , 55
        , 57
        , 58
        , 59
        , 60
        , 61
        , 62
        , 63
        , 63
        , 65
        , 66
        , 67
        , 68
        , 69
        , 70
        , 71
        , 71
        , 40
        , 20
        , 33
        , 41
        , 48
        , 53
        , 57
        , 61
        , 64
        , 66
        , 69
        , 71
        , 73
        , 75
        , 76
        , 78
        , 80
        , 82
        , 85
        , 87
        , 89
        , 91
        , 92
        , 94
        , 96
        , 98
        , 101
        , 103
        , 105
        , 107
        , 108
        , 110
        , 112
        , 114
        , 117
        , 119
        , 121
        , 123
        , 124
        , 126
        , 128
        , 40
        , 23
        , 39
        , 51
        , 60
        , 67
        , 73
        , 79
        , 83
        , 87
        , 91
        , 94
        , 97
        , 100
        , 102
        , 105
        , 107
        , 111
        , 115
        , 118
        , 121
        , 124
        , 126
        , 129
        , 131
        , 135
        , 139
        , 142
        , 145
        , 148
        , 150
        , 153
        , 155
        , 159
        , 163
        , 166
        , 169
        , 172
        , 174
        , 177
        , 179
        , 35
        , 28
        , 49
        , 65
        , 78
        , 89
        , 99
        , 107
        , 114
        , 120
        , 126
        , 132
        , 136
        , 141
        , 145
        , 149
        , 153
        , 159
        , 165
        , 171
        , 176
        , 180
        , 185
        , 189
        , 192
        , 199
        , 205
        , 211
        , 216
        , 220
        , 225
        , 229
        , 232
        , 239
        , 245
        , 251
        , 21
        , 33
        , 58
        , 79
        , 97
        , 112
        , 125
        , 137
        , 148
        , 157
        , 166
        , 174
        , 182
        , 189
        , 195
        , 201
        , 207
        , 217
        , 227
        , 235
        , 243
        , 251
        , 17
        , 35
        , 63
        , 86
        , 106
        , 123
        , 139
        , 152
        , 165
        , 177
        , 187
        , 197
        , 206
        , 214
        , 222
        , 230
        , 237
        , 250
        , 25
        , 31
        , 55
        , 75
        , 91
        , 105
        , 117
        , 128
        , 138
        , 146
        , 154
        , 161
        , 168
        , 174
        , 180
        , 185
        , 190
        , 200
        , 208
        , 215
        , 222
        , 229
        , 235
        , 240
        , 245
        , 255
        , 16
        , 36
        , 65
        , 89
        , 110
        , 128
        , 144
        , 159
        , 173
        , 185
        , 196
        , 207
        , 217
        , 226
        , 234
        , 242
        , 250
        , 11
        , 41
        , 74
        , 103
        , 128
        , 151
        , 172
        , 191
        , 209
        , 225
        , 241
        , 255
        , 9
        , 43
        , 79
        , 110
        , 138
        , 163
        , 186
        , 207
        , 227
        , 246
        , 12
        , 39
        , 71
        , 99
        , 123
        , 144
        , 164
        , 182
        , 198
        , 214
        , 228
        , 241
        , 253
        , 9
        , 44
        , 81
        , 113
        , 142
        , 168
        , 192
        , 214
        , 235
        , 255
        , 7
        , 49
        , 90
        , 127
        , 160
        , 191
        , 220
        , 247
        , 6
        , 51
        , 95
        , 134
        , 170
        , 203
        , 234
        , 7
        , 47
        , 87
        , 123
        , 155
        , 184
        , 212
        , 237
        , 6
        , 52
        , 97
        , 137
        , 174
        , 208
        , 240
        , 5
        , 57
        , 106
        , 151
        , 192
        , 231
        , 5
        , 59
        , 111
        , 158
        , 202
        , 243
        , 5
        , 55
        , 103
        , 147
        , 187
        , 224
        , 5
        , 60
        , 113
        , 161
        , 206
        , 248
        , 4
        , 65
        , 122
        , 175
        , 224
        , 4
        , 67
        , 127
        , 182
        , 234
        ]


cacheCaps : FlatArray Int
cacheCaps =
    FlatArray.fromList
        [ 224
        , 224
        , 224
        , 224
        , 224
        , 224
        , 224
        , 224
        , 160
        , 160
        , 160
        , 160
        , 185
        , 185
        , 185
        , 178
        , 178
        , 168
        , 134
        , 61
        , 37
        , 224
        , 224
        , 224
        , 224
        , 224
        , 224
        , 224
        , 224
        , 240
        , 240
        , 240
        , 240
        , 207
        , 207
        , 207
        , 198
        , 198
        , 183
        , 144
        , 66
        , 40
        , 160
        , 160
        , 160
        , 160
        , 160
        , 160
        , 160
        , 160
        , 185
        , 185
        , 185
        , 185
        , 193
        , 193
        , 193
        , 183
        , 183
        , 172
        , 138
        , 64
        , 38
        , 240
        , 240
        , 240
        , 240
        , 240
        , 240
        , 240
        , 240
        , 207
        , 207
        , 207
        , 207
        , 204
        , 204
        , 204
        , 193
        , 193
        , 180
        , 143
        , 66
        , 40
        , 185
        , 185
        , 185
        , 185
        , 185
        , 185
        , 185
        , 185
        , 193
        , 193
        , 193
        , 193
        , 193
        , 193
        , 193
        , 183
        , 183
        , 172
        , 138
        , 65
        , 39
        , 207
        , 207
        , 207
        , 207
        , 207
        , 207
        , 207
        , 207
        , 204
        , 204
        , 204
        , 204
        , 201
        , 201
        , 201
        , 188
        , 188
        , 176
        , 141
        , 66
        , 40
        , 193
        , 193
        , 193
        , 193
        , 193
        , 193
        , 193
        , 193
        , 193
        , 193
        , 193
        , 193
        , 194
        , 194
        , 194
        , 184
        , 184
        , 173
        , 139
        , 65
        , 39
        , 204
        , 204
        , 204
        , 204
        , 204
        , 204
        , 204
        , 204
        , 201
        , 201
        , 201
        , 201
        , 198
        , 198
        , 198
        , 187
        , 187
        , 175
        , 140
        , 66
        , 40
        ]


energyModel : FlatArray Int
energyModel =
    FlatArray.fromList
        [ 72
        , 127
        , 65
        , 129
        , 66
        , 128
        , 65
        , 128
        , 64
        , 128
        , 62
        , 128
        , 64
        , 128
        , 64
        , 128
        , 92
        , 78
        , 92
        , 79
        , 92
        , 78
        , 90
        , 79
        , 116
        , 41
        , 115
        , 40
        , 114
        , 40
        , 132
        , 26
        , 132
        , 26
        , 145
        , 17
        , 161
        , 12
        , 176
        , 10
        , 177
        , 11
        , 24
        , 179
        , 48
        , 138
        , 54
        , 135
        , 54
        , 132
        , 53
        , 134
        , 56
        , 133
        , 55
        , 132
        , 55
        , 132
        , 61
        , 114
        , 70
        , 96
        , 74
        , 88
        , 75
        , 88
        , 87
        , 74
        , 89
        , 66
        , 91
        , 67
        , 100
        , 59
        , 108
        , 50
        , 120
        , 40
        , 122
        , 37
        , 97
        , 43
        , 78
        , 50
        , 83
        , 78
        , 84
        , 81
        , 88
        , 75
        , 86
        , 74
        , 87
        , 71
        , 90
        , 73
        , 93
        , 74
        , 93
        , 74
        , 109
        , 40
        , 114
        , 36
        , 117
        , 34
        , 117
        , 34
        , 143
        , 17
        , 145
        , 18
        , 146
        , 19
        , 162
        , 12
        , 165
        , 10
        , 178
        , 7
        , 189
        , 6
        , 190
        , 8
        , 177
        , 9
        , 23
        , 178
        , 54
        , 115
        , 63
        , 102
        , 66
        , 98
        , 69
        , 99
        , 74
        , 89
        , 71
        , 91
        , 73
        , 91
        , 78
        , 89
        , 86
        , 80
        , 92
        , 66
        , 93
        , 64
        , 102
        , 59
        , 103
        , 60
        , 104
        , 60
        , 117
        , 52
        , 123
        , 44
        , 138
        , 35
        , 133
        , 31
        , 97
        , 38
        , 77
        , 45
        , 61
        , 90
        , 93
        , 60
        , 105
        , 42
        , 107
        , 41
        , 110
        , 45
        , 116
        , 38
        , 113
        , 38
        , 112
        , 38
        , 124
        , 26
        , 132
        , 27
        , 136
        , 19
        , 140
        , 20
        , 155
        , 14
        , 159
        , 16
        , 158
        , 18
        , 170
        , 13
        , 177
        , 10
        , 187
        , 8
        , 192
        , 6
        , 175
        , 9
        , 159
        , 10
        , 21
        , 178
        , 59
        , 110
        , 71
        , 86
        , 75
        , 85
        , 84
        , 83
        , 91
        , 66
        , 88
        , 73
        , 87
        , 72
        , 92
        , 75
        , 98
        , 72
        , 105
        , 58
        , 107
        , 54
        , 115
        , 52
        , 114
        , 55
        , 112
        , 56
        , 129
        , 51
        , 132
        , 40
        , 150
        , 33
        , 140
        , 29
        , 98
        , 35
        , 77
        , 42
        , 42
        , 121
        , 96
        , 66
        , 108
        , 43
        , 111
        , 40
        , 117
        , 44
        , 123
        , 32
        , 120
        , 36
        , 119
        , 33
        , 127
        , 33
        , 134
        , 34
        , 139
        , 21
        , 147
        , 23
        , 152
        , 20
        , 158
        , 25
        , 154
        , 26
        , 166
        , 21
        , 173
        , 16
        , 184
        , 13
        , 184
        , 10
        , 150
        , 13
        , 139
        , 15
        , 22
        , 178
        , 63
        , 114
        , 74
        , 82
        , 84
        , 83
        , 92
        , 82
        , 103
        , 62
        , 96
        , 72
        , 96
        , 67
        , 101
        , 73
        , 107
        , 72
        , 113
        , 55
        , 118
        , 52
        , 125
        , 52
        , 118
        , 52
        , 117
        , 55
        , 135
        , 49
        , 137
        , 39
        , 157
        , 32
        , 145
        , 29
        , 97
        , 33
        , 77
        , 40
        ]


bandAllocation : FlatArray Int
bandAllocation =
    FlatArray.fromList
        [ 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 90
        , 80
        , 75
        , 69
        , 63
        , 56
        , 49
        , 40
        , 34
        , 29
        , 20
        , 18
        , 10
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 110
        , 100
        , 90
        , 84
        , 78
        , 71
        , 65
        , 58
        , 51
        , 45
        , 39
        , 32
        , 26
        , 20
        , 12
        , 0
        , 0
        , 0
        , 0
        , 0
        , 0
        , 118
        , 110
        , 103
        , 93
        , 86
        , 80
        , 75
        , 70
        , 65
        , 59
        , 53
        , 47
        , 40
        , 31
        , 23
        , 15
        , 4
        , 0
        , 0
        , 0
        , 0
        , 126
        , 119
        , 112
        , 104
        , 95
        , 89
        , 83
        , 78
        , 72
        , 66
        , 60
        , 54
        , 47
        , 39
        , 32
        , 25
        , 17
        , 12
        , 1
        , 0
        , 0
        , 134
        , 127
        , 120
        , 114
        , 103
        , 97
        , 91
        , 85
        , 78
        , 72
        , 66
        , 60
        , 54
        , 47
        , 41
        , 35
        , 29
        , 23
        , 16
        , 10
        , 1
        , 144
        , 137
        , 130
        , 124
        , 113
        , 107
        , 101
        , 95
        , 88
        , 82
        , 76
        , 70
        , 64
        , 57
        , 51
        , 45
        , 39
        , 33
        , 26
        , 15
        , 1
        , 152
        , 145
        , 138
        , 132
        , 123
        , 117
        , 111
        , 105
        , 98
        , 92
        , 86
        , 80
        , 74
        , 67
        , 61
        , 55
        , 49
        , 43
        , 36
        , 20
        , 1
        , 162
        , 155
        , 148
        , 142
        , 133
        , 127
        , 121
        , 115
        , 108
        , 102
        , 96
        , 90
        , 84
        , 77
        , 71
        , 65
        , 59
        , 53
        , 46
        , 30
        , 1
        , 172
        , 165
        , 158
        , 152
        , 143
        , 137
        , 131
        , 125
        , 118
        , 112
        , 106
        , 100
        , 94
        , 87
        , 81
        , 75
        , 69
        , 63
        , 56
        , 45
        , 20
        , 200
        , 200
        , 200
        , 200
        , 200
        , 200
        , 200
        , 200
        , 198
        , 193
        , 188
        , 183
        , 178
        , 173
        , 168
        , 163
        , 158
        , 153
        , 148
        , 129
        , 104
        ]



-- ENERGY (quant_bands.c)


coarseEnergy : Int -> Int -> Bool -> Ec -> Array Float -> ( Array Float, Ec )
coarseEnergy lm end intra ec0 energy0 =
    let
        ( coef, beta ) =
            if intra then
                ( 0, 4915 / 32768 )

            else
                ( toFloat (at lm (FlatArray.fromList [ 29440, 26112, 21248, 16384 ])) / 32768
                , toFloat (at lm (FlatArray.fromList [ 30147, 22282, 12124, 6554 ])) / 32768
                )

        budget : Int
        budget =
            ec0.storage * 8

        model : Int
        model =
            lm * 84 + boolToInt intra * 42
    in
    List.foldl
        (\i ( energy, prev, ec ) ->
            let
                tell : Int
                tell =
                    ecTell ec

                ( qi, ec2 ) =
                    if budget - tell >= 15 then
                        let
                            pi_ : Int
                            pi_ =
                                model + 2 * min i 20
                        in
                        decodeLaplace (at pi_ energyModel * 128) (at (pi_ + 1) energyModel * 64) ec

                    else if budget - tell >= 2 then
                        ecIcdf [ 2, 1, 0 ] 2 ec
                            |> Tuple.mapFirst
                                (\symbol ->
                                    if Bitwise.and symbol 1 == 1 then
                                        -(Bitwise.shiftRightBy 1 symbol) - 1

                                    else
                                        Bitwise.shiftRightBy 1 symbol
                                )

                    else if budget - tell >= 1 then
                        ecBit 1 ec |> Tuple.mapFirst negate

                    else
                        ( -1, ec )

                q : Float
                q =
                    toFloat qi

                old : Float
                old =
                    max -9 (atF i energy)
            in
            ( Array.set i (coef * old + prev + q) energy, prev + q - beta * q, ec2 )
        )
        ( energy0, 0, ec0 )
        (List.range 0 (end - 1))
        |> (\( energy, _, ec ) -> ( energy, ec ))


fineEnergy : Int -> Array Int -> Ec -> Array Float -> ( Array Float, Ec )
fineEnergy end fineQuant ec0 energy0 =
    List.foldl
        (\i ( energy, ec ) ->
            let
                fine : Int
                fine =
                    Array.get i fineQuant |> Maybe.withDefault 0
            in
            if fine <= 0 then
                ( energy, ec )

            else
                let
                    ( q2, ec2 ) =
                        ecBits fine ec

                    offset : Float
                    offset =
                        (toFloat q2 + 0.5) * toFloat (pow2 (14 - fine)) / 16384 - 0.5
                in
                ( Array.set i (atF i energy + offset) energy, ec2 )
        )
        ( energy0, ec0 )
        (List.range 0 (end - 1))


energyFinalise : Int -> Array Int -> Array Bool -> Int -> Ec -> Array Float -> ( Array Float, Ec )
energyFinalise end fineQuant finePriority bitsLeft0 ec0 energy0 =
    List.foldl
        (\( prio, i ) ( energy, left, ec ) ->
            let
                fine : Int
                fine =
                    Array.get i fineQuant |> Maybe.withDefault 0
            in
            if left < 1 || fine >= 8 || (Array.get i finePriority |> Maybe.withDefault False) /= (prio == 1) then
                ( energy, left, ec )

            else
                let
                    ( q2, ec2 ) =
                        ecBits 1 ec

                    offset : Float
                    offset =
                        (toFloat q2 - 0.5) * toFloat (pow2 (13 - fine)) / 16384
                in
                ( Array.set i (atF i energy + offset) energy, left - 1, ec2 )
        )
        ( energy0, bitsLeft0, ec0 )
        (List.concatMap (\prio -> List.map (\i -> ( prio, i )) (List.range 0 (end - 1))) [ 0, 1 ])
        |> (\( energy, _, ec ) -> ( energy, ec ))



-- TIME-FREQUENCY RESOLUTION (celt_decoder.c)


decodeTf : Int -> Bool -> Int -> Ec -> ( Array Int, Ec )
decodeTf end isTransient lm ec0 =
    let
        budget0 : Int
        budget0 =
            ec0.storage * 8

        transient : Int
        transient =
            boolToInt isTransient

        selectRsv : Bool
        selectRsv =
            lm
                > 0
                && ecTell ec0
                + (if isTransient then
                    2

                   else
                    4
                  )
                + 1
                <= budget0

        budget : Int
        budget =
            budget0 - boolToInt selectRsv

        ( raw, changed, ec1 ) =
            List.foldl
                (\i ( done, ( curr, ch ), ec ) ->
                    let
                        logp : Int
                        logp =
                            if i == 0 then
                                if isTransient then
                                    2

                                else
                                    4

                            else if isTransient then
                                4

                            else
                                5
                    in
                    if ecTell ec + logp <= budget then
                        let
                            ( bit, ec2 ) =
                                ecBit logp ec

                            curr2 : Int
                            curr2 =
                                Bitwise.xor curr bit
                        in
                        ( curr2 :: done, ( curr2, Bitwise.or ch curr2 ), ec2 )

                    else
                        ( curr :: done, ( curr, ch ), ec )
                )
                ( [], ( 0, 0 ), ec0 )
                (List.range 0 (end - 1))
                |> (\( done, ( _, ch ), ec ) -> ( List.reverse done, ch, ec ))

        ( select, ec3 ) =
            if
                selectRsv
                    && at (lm * 8 + 4 * transient + changed) tfSelect
                    /= at (lm * 8 + 4 * transient + 2 + changed) tfSelect
            then
                ecBit 1 ec1

            else
                ( 0, ec1 )
    in
    ( Array.fromList (List.map (\r -> at (lm * 8 + 4 * transient + 2 * select + r) tfSelect) raw), ec3 )



-- BIT ALLOCATION (rate.c)


type alias Allocation =
    { codedBands : Int, balance : Int, pulses : Array Int, fineQuant : Array Int, finePriority : Array Bool }


getI : Int -> Array Int -> Int
getI i array =
    Array.get i array |> Maybe.withDefault 0


computeAllocation : Int -> Array Int -> Array Int -> Int -> Int -> Int -> Ec -> ( Allocation, Ec )
computeAllocation end offsets cap allocTrim totalIn lm ec =
    let
        total0 : Int
        total0 =
            max totalIn 0

        skipRsv : Int
        skipRsv =
            if total0 >= 8 then
                8

            else
                0

        total : Int
        total =
            total0 - skipRsv

        bands : List Int
        bands =
            List.range 0 (end - 1)

        thresh : Array Int
        thresh =
            Array.fromList (List.map (\j -> max 8 (Bitwise.shiftRightBy 4 (3 * bandWidth j * pow2 lm * 8))) bands)

        trimOffset : Array Int
        trimOffset =
            Array.fromList
                (List.map
                    (\j ->
                        Bitwise.shiftRightBy 6 (bandWidth j * (allocTrim - 5 - lm) * (end - j - 1) * pow2 (lm + 3))
                            - (if bandWidth j * pow2 lm == 1 then
                                8

                               else
                                0
                              )
                    )
                    bands
                )

        vectorBits : Int -> Int -> Int
        vectorBits v j =
            Bitwise.shiftRightBy 2 (bandWidth j * at (v * 21 + j) bandAllocation * pow2 lm)

        trimmed : Int -> Int -> Int
        trimmed bits j =
            if bits > 0 then
                max 0 (bits + getI j trimOffset)

            else
                bits

        psumFor : Int -> Int
        psumFor mid =
            List.foldr
                (\j ( psum, done ) ->
                    let
                        bitsj : Int
                        bitsj =
                            trimmed (vectorBits mid j) j + getI j offsets
                    in
                    if bitsj >= getI j thresh || done then
                        ( psum + min bitsj (getI j cap), True )

                    else if bitsj >= 8 then
                        ( psum + 8, False )

                    else
                        ( psum, False )
                )
                ( 0, False )
                bands
                |> Tuple.first

        lo : Int
        lo =
            bisect 8 1 10

        bisect : Int -> Int -> Int -> Int
        bisect steps low high =
            if steps <= 0 || low > high then
                low

            else
                let
                    mid : Int
                    mid =
                        low + (high - low) // 2
                in
                if psumFor mid > total then
                    bisect (steps - 1) low (mid - 1)

                else
                    bisect (steps - 1) (mid + 1) high

        loV : Int
        loV =
            lo - 1

        hiV : Int
        hiV =
            lo

        ( bits1, bits2, skipStart ) =
            List.foldl
                (\j ( b1, b2, skip ) ->
                    let
                        bits1j : Int
                        bits1j =
                            trimmed (vectorBits loV j) j
                                + (if loV > 0 then
                                    getI j offsets

                                   else
                                    0
                                  )

                        bits2j : Int
                        bits2j =
                            (if hiV >= 11 then
                                getI j cap

                             else
                                trimmed (vectorBits hiV j) j
                            )
                                + getI j offsets
                    in
                    ( Array.push bits1j b1
                    , Array.push (max 0 (bits2j - bits1j)) b2
                    , if getI j offsets > 0 then
                        j

                      else
                        skip
                    )
                )
                ( Array.empty, Array.empty, 0 )
                bands
    in
    interpBits2Pulses end skipStart bits1 bits2 thresh cap total skipRsv lm ec


{-| The allocation for an encoder that has used this many bits and has this range, and whether it has to write a
True bit (of probability 1/2) for it: it drops only the bands that the decoder drops without being told.
-}
allocationFor : { totalBits : Int, rng : Int } -> Int -> Int -> Array Int -> Int -> Int -> Int -> ( Allocation, Bool )
allocationFor encoder storage end cap allocTrim bits lm =
    let
        -- One that reads True at the first question, which is whether to keep all the bands left.
        reads : Ec
        reads =
            { bytes = FlatArray.empty
            , storage = storage
            , offs = 0
            , endOffs = 0
            , endWindow = 0
            , endBits = 0
            , totalBits = encoder.totalBits
            , rng = encoder.rng
            , val = 0
            , rem = 0
            , ext = 0
            }

        ( allocation, after ) =
            computeAllocation end (Array.repeat end 0) cap allocTrim bits lm reads
    in
    ( allocation, after.rng /= encoder.rng || after.totalBits /= encoder.totalBits )


interpBits2Pulses :
    Int
    -> Int
    -> Array Int
    -> Array Int
    -> Array Int
    -> Array Int
    -> Int
    -> Int
    -> Int
    -> Ec
    -> ( Allocation, Ec )
interpBits2Pulses end skipStart bits1 bits2 thresh cap total0 skipRsv lm ec0 =
    let
        bands : List Int
        bands =
            List.range 0 (end - 1)

        tmpFor : Int -> Int -> Int
        tmpFor mid j =
            getI j bits1 + Bitwise.shiftRightBy 6 (mid * getI j bits2)

        ( lo, _ ) =
            List.foldl
                (\_ ( low, high ) ->
                    let
                        mid : Int
                        mid =
                            (low + high) // 2

                        psum : Int
                        psum =
                            List.foldr
                                (\j ( sum, done ) ->
                                    let
                                        tmp : Int
                                        tmp =
                                            tmpFor mid j
                                    in
                                    if tmp >= getI j thresh || done then
                                        ( sum + min tmp (getI j cap), True )

                                    else if tmp >= 8 then
                                        ( sum + 8, False )

                                    else
                                        ( sum, False )
                                )
                                ( 0, False )
                                bands
                                |> Tuple.first
                    in
                    if psum > total0 then
                        ( low, mid )

                    else
                        ( mid, high )
                )
                ( 0, 64 )
                (List.range 1 6)

        ( bitsStart, psumStart ) =
            List.foldr
                (\j ( bits, ( psum, done ) ) ->
                    let
                        tmp0 : Int
                        tmp0 =
                            tmpFor lo j

                        ( tmp, done2 ) =
                            if tmp0 < getI j thresh && not done then
                                ( if tmp0 >= 8 then
                                    8

                                  else
                                    0
                                , False
                                )

                            else
                                ( tmp0, True )

                        capped : Int
                        capped =
                            min tmp (getI j cap)
                    in
                    ( Array.set j capped bits, ( psum + capped, done2 ) )
                )
                ( Array.repeat end 0, ( 0, False ) )
                bands
                |> Tuple.mapSecond Tuple.first

        -- Skipping bands from the end.
        skip : Int -> Array Int -> Int -> Int -> Ec -> ( ( Int, Array Int ), ( Int, Int ), Ec )
        skip bandsLeft bits psum total ec =
            let
                j : Int
                j =
                    bandsLeft - 1
            in
            if j <= skipStart then
                ( ( bandsLeft, bits ), ( psum, total + skipRsv ), ec )

            else
                let
                    left : Int
                    left =
                        total - psum

                    percoeff : Int
                    percoeff =
                        over left (band bandsLeft)

                    left2 : Int
                    left2 =
                        left - band bandsLeft * percoeff

                    rem : Int
                    rem =
                        max (left2 - band j) 0

                    bandBits0 : Int
                    bandBits0 =
                        getI j bits + percoeff * (band bandsLeft - band j) + rem

                    ( ( stop, bandBits ), psum2, ec2 ) =
                        if bandBits0 >= max (getI j thresh) 16 then
                            let
                                ( keep, ec3 ) =
                                    ecBitLogp 1 ec
                            in
                            ( ( keep, bandBits0 - 8 ), psum + 8, ec3 )

                        else
                            ( ( False, bandBits0 ), psum, ec )
                in
                if stop then
                    ( ( bandsLeft, bits ), ( psum, total ), ec2 )

                else
                    let
                        psum3 : Int
                        psum3 =
                            psum2 - getI j bits

                        ( newBits, psum4 ) =
                            if bandBits >= 8 then
                                ( 8, psum3 + 8 )

                            else
                                ( 0, psum3 )
                    in
                    skip (bandsLeft - 1) (Array.set j newBits bits) psum4 total ec2

        ( ( codedBands, bitsSkipped ), ( psumEnd, totalEnd ), ec1 ) =
            skip end bitsStart psumStart total0 ec0

        left0 : Int
        left0 =
            totalEnd - psumEnd

        percoeffEnd : Int
        percoeffEnd =
            over left0 (band codedBands)

        coded : List Int
        coded =
            List.range 0 (codedBands - 1)

        bitsSpread : Array Int
        bitsSpread =
            List.foldl
                (\j ( bits, left ) ->
                    let
                        tmp : Int
                        tmp =
                            min left (bandWidth j)
                    in
                    ( Array.set j (getI j bits + percoeffEnd * bandWidth j + tmp) bits, left - tmp )
                )
                ( bitsSkipped, left0 - band codedBands * percoeffEnd )
                coded
                |> Tuple.first

        logM : Int
        logM =
            lm * 8

        ( codedResult, balanceEnd ) =
            List.foldl
                (\j ( ( pulses, fine, prio ), balance ) ->
                    let
                        n : Int
                        n =
                            bandWidth j * pow2 lm

                        bit : Int
                        bit =
                            getI j bitsSpread + balance
                    in
                    if n > 1 then
                        let
                            excess0 : Int
                            excess0 =
                                max (bit - getI j cap) 0

                            bitsJ : Int
                            bitsJ =
                                bit - excess0

                            den : Int
                            den =
                                n

                            nClogN : Int
                            nClogN =
                                den * (at j logN + logM)

                            offset0 : Int
                            offset0 =
                                Bitwise.shiftRightBy 1 nClogN
                                    - den
                                    * 21
                                    + (if n == 2 then
                                        den * 2

                                       else
                                        0
                                      )

                            offset : Int
                            offset =
                                if bitsJ + offset0 < den * 16 then
                                    offset0 + Bitwise.shiftRightBy 2 nClogN

                                else if bitsJ + offset0 < den * 24 then
                                    offset0 + Bitwise.shiftRightBy 3 nClogN

                                else
                                    offset0

                            ebits0 : Int
                            ebits0 =
                                Bitwise.shiftRightBy 3 (max 0 (bitsJ + offset + den * 4) // den)

                            ebits1 : Int
                            ebits1 =
                                min 8
                                    (if ebits0 > Bitwise.shiftRightBy 3 bitsJ then
                                        Bitwise.shiftRightBy 3 bitsJ

                                     else
                                        ebits0
                                    )

                            prio1 : Bool
                            prio1 =
                                ebits1 * den * 8 >= bitsJ + offset

                            pvqBits : Int
                            pvqBits =
                                bitsJ - ebits1 * 8

                            ( ebits2, prio2, excess2 ) =
                                extraFine excess0 ebits1 prio1 balance
                        in
                        ( ( Array.set j pvqBits pulses, Array.set j ebits2 fine, Array.set j prio2 prio ), excess2 )

                    else
                        let
                            excess0 : Int
                            excess0 =
                                max 0 (bit - 8)

                            ( ebits2, prio2, excess2 ) =
                                extraFine excess0 0 True balance
                        in
                        ( ( Array.set j (bit - excess0) pulses, Array.set j ebits2 fine, Array.set j prio2 prio )
                        , excess2
                        )
                )
                ( ( bitsSpread, Array.repeat end 0, Array.repeat end False ), 0 )
                coded

        ( pulsesAll, fineAll, prioAll ) =
            List.foldl
                (\j ( pulses, fine, prio ) ->
                    let
                        ebits : Int
                        ebits =
                            Bitwise.shiftRightBy 3 (getI j bitsSpread)
                    in
                    ( Array.set j 0 pulses, Array.set j ebits fine, Array.set j (ebits < 1) prio )
                )
                codedResult
                (List.range codedBands (end - 1))
    in
    ( { codedBands = codedBands, balance = balanceEnd, pulses = pulsesAll, fineQuant = fineAll, finePriority = prioAll }
    , ec1
    )


{-| Bits over a band's cap go to its fine energy, as far as they can.
-}
extraFine : Int -> Int -> Bool -> Int -> ( Int, Bool, Int )
extraFine excess ebits prio balance =
    if excess > 0 then
        let
            extra : Int
            extra =
                min (Bitwise.shiftRightBy 3 excess) (8 - ebits)
        in
        ( ebits + extra, extra * 8 >= excess - balance, excess - extra * 8 )

    else
        ( ebits, prio, excess )



-- PULSES (cwrs.c, vq.c)


{-| U(n, k) of cwrs.c for n and k up to 177, capped where they no longer fit: those are never used.
-}
pvqU : Array (FlatArray Int)
pvqU =
    List.foldl
        (\_ rows ->
            case rows of
                previous :: _ ->
                    let
                        row : FlatArray Int
                        row =
                            List.foldl
                                (\k done ->
                                    case done of
                                        left :: _ ->
                                            min 1099511627776 (at k previous + left + at (k - 1) previous) :: done

                                        [] ->
                                            [ 0 ]
                                )
                                []
                                (List.range 0 pvqMax)
                                |> List.reverse
                                |> FlatArray.fromList
                    in
                    row :: rows

                [] ->
                    rows
        )
        [ FlatArray.fromList (1 :: List.repeat pvqMax 0) ]
        (List.range 1 pvqMax)
        |> List.reverse
        |> Array.fromList


pvqMax : Int
pvqMax =
    177


u : Int -> Int -> Int
u n k =
    Array.get (min n k) pvqU |> Maybe.map (at (max n k)) |> Maybe.withDefault 0


{-| The pulses of a band of n numbers with k pulses, from their number (cwrsi).
-}
decodePulses : Int -> Int -> Ec -> ( List Int, Ec )
decodePulses n k ec =
    let
        ( index, ec2 ) =
            ecUint (u n k + u n (k + 1)) ec
    in
    ( cwrsi n k index [], ec2 )


signed : Bool -> Int -> Int
signed negative v =
    if negative then
        -v

    else
        v


cwrsi : Int -> Int -> Int -> List Int -> List Int
cwrsi n k i done =
    if n > 2 then
        if k >= n then
            let
                p : Int
                p =
                    u n (k + 1)

                negative : Bool
                negative =
                    i >= p

                i1 : Int
                i1 =
                    if negative then
                        i - p

                    else
                        i

                k1 : Int
                k1 =
                    if u n n > i1 then
                        doDown n (\kk -> u kk n > i1) n

                    else
                        whileDown k (\kk -> u n kk > i1) k
            in
            cwrsi (n - 1) k1 (i1 - u n k1) (signed negative (k - k1) :: done)

        else
            let
                p : Int
                p =
                    u k n

                q : Int
                q =
                    u (k + 1) n
            in
            if p <= i && i < q then
                cwrsi (n - 1) k (i - p) (0 :: done)

            else
                let
                    negative : Bool
                    negative =
                        i >= q

                    i1 : Int
                    i1 =
                        if negative then
                            i - q

                        else
                            i

                    k1 : Int
                    k1 =
                        doDown k (\kk -> u kk n > i1) k
                in
                cwrsi (n - 1) k1 (i1 - u k1 n) (signed negative (k - k1) :: done)

    else
        let
            p : Int
            p =
                2 * k + 1

            negative : Bool
            negative =
                i >= p

            i1 : Int
            i1 =
                if negative then
                    i - p

                else
                    i

            k1 : Int
            k1 =
                (i1 + 1) // 2

            i2 : Int
            i2 =
                if k1 > 0 then
                    i1 - (2 * k1 - 1)

                else
                    i1
        in
        List.reverse (signed (i2 == 1) k1 :: signed negative (k - k1) :: done)


{-| The C's `do k--; while (still(k))`.
-}
doDown : Int -> (Int -> Bool) -> Int -> Int
doDown steps still k =
    if steps <= 0 || k <= 0 then
        max 0 (k - 1)

    else if still (k - 1) then
        doDown (steps - 1) still (k - 1)

    else
        k - 1


{-| The C's `while (still(k)) k--;`.
-}
whileDown : Int -> (Int -> Bool) -> Int -> Int
whileDown steps still k =
    if steps <= 0 || k <= 0 then
        max 0 k

    else if still k then
        whileDown (steps - 1) still (k - 1)

    else
        k


unquantPulses : Int -> Int -> Int -> Int -> Float -> Ec -> ( Int, Array Float, Ec )
unquantPulses n k spread blocks gain ec =
    let
        ( pulses, ec2 ) =
            decodePulses n k ec

        ryy : Float
        ryy =
            List.foldl (\v sum -> sum + toFloat (v * v)) 0 pulses

        g : Float
        g =
            gain / sqrt ryy

        x : Array Float
        x =
            Array.fromList (List.map (\v -> g * toFloat v) pulses)

        pulseArray : Array Int
        pulseArray =
            Array.fromList pulses

        mask : Int
        mask =
            if blocks <= 1 then
                1

            else
                let
                    n0 : Int
                    n0 =
                        n // blocks
                in
                List.foldl
                    (\b m ->
                        if List.any (\j -> getI (b * n0 + j) pulseArray /= 0) (List.range 0 (n0 - 1)) then
                            Bitwise.or m (Bitwise.shiftLeftBy b 1)

                        else
                            m
                    )
                    0
                    (List.range 0 (blocks - 1))
    in
    ( mask, expRotation x n blocks k spread, ec2 )


{-| Undoes the encoder's `rotateForward`.
-}
expRotation : Array Float -> Int -> Int -> Int -> Int -> Array Float
expRotation x len stride k spread =
    case rotationFor len stride k spread of
        Just { c, s, stride2, part } ->
            List.foldl
                (\i y ->
                    let
                        first : Array Float
                        first =
                            if stride2 > 0 then
                                rotation1 (i * part) part stride2 s c y

                            else
                                y
                    in
                    rotation1 (i * part) part 1 c s first
                )
                x
                (List.range 0 (stride - 1))

        Nothing ->
            x


{-| Spreads the numbers of a band a little into each other, so that few pulses don't sound like tones.
-}
rotateForward : Array Float -> Int -> Int -> Int -> Int -> Array Float
rotateForward x len stride k spread =
    case rotationFor len stride k spread of
        Just { c, s, stride2, part } ->
            List.foldl
                (\i y ->
                    let
                        first : Array Float
                        first =
                            rotation1 (i * part) part 1 c -s y
                    in
                    if stride2 > 0 then
                        rotation1 (i * part) part stride2 s -c first

                    else
                        first
                )
                x
                (List.range 0 (stride - 1))

        Nothing ->
            x


rotationFor : Int -> Int -> Int -> Int -> Maybe { c : Float, s : Float, stride2 : Int, part : Int }
rotationFor len stride k spread =
    if 2 * k >= len || spread == 0 then
        Nothing

    else
        let
            factor : Int
            factor =
                at (spread - 1) (FlatArray.fromList [ 15, 10, 5 ])

            gain : Float
            gain =
                toFloat len / toFloat (len + factor * k)

            theta : Float
            theta =
                0.5 * gain * gain
        in
        Just
            { c = cos (0.5 * pi * theta)
            , s = cos (0.5 * pi * (1 - theta))
            , stride2 =
                if len >= 8 * stride then
                    List.foldl
                        (\_ s2 ->
                            if (s2 * s2 + s2) * stride + Bitwise.shiftRightBy 2 stride < len then
                                s2 + 1

                            else
                                s2
                        )
                        1
                        (List.range 1 len)

                else
                    0
            , part = len // stride
            }


rotation1 : Int -> Int -> Int -> Float -> Float -> Array Float -> Array Float
rotation1 offset len stride c s x0 =
    let
        step : Int -> Array Float -> Array Float
        step i x =
            let
                x1 : Float
                x1 =
                    atF (offset + i) x

                x2 : Float
                x2 =
                    atF (offset + i + stride) x
            in
            x
                |> Array.set (offset + i + stride) (c * x2 + s * x1)
                |> Array.set (offset + i) (c * x1 - s * x2)
    in
    List.foldr step
        (List.foldl step x0 (List.range 0 (len - stride - 1)))
        (List.range 0 (len - 2 * stride - 1))


renormalise : Float -> Array Float -> Array Float
renormalise gain x =
    let
        e : Float
        e =
            1.0e-15 + Array.foldl (\v sum -> sum + v * v) 0 x
    in
    Array.map (\v -> v * gain / sqrt e) x


lcg : Int -> Int
lcg seed =
    modBy 4294967296 (1664525 * seed + 1013904223)



-- BANDS (bands.c)


type alias Ctx =
    { ec : Ec, remaining : Int, seed : Int }


type alias BandInfo =
    { i : Int, spread : Int, tfChange : Int }


haar1 : Int -> Int -> Array Float -> Array Float
haar1 n0 stride x0 =
    List.foldl
        (\( i, j ) x ->
            let
                a : Float
                a =
                    0.70710678 * atF (stride * 2 * j + i) x

                b : Float
                b =
                    0.70710678 * atF (stride * (2 * j + 1) + i) x
            in
            x
                |> Array.set (stride * 2 * j + i) (a + b)
                |> Array.set (stride * (2 * j + 1) + i) (a - b)
        )
        x0
        (List.concatMap (\i -> List.map (\j -> ( i, j )) (List.range 0 (n0 // 2 - 1))) (List.range 0 (stride - 1)))


{-| Where number (block i, place j) goes when the blocks are put one after the other.
-}
hadamardPlace : Int -> Int -> Bool -> Int -> Int
hadamardPlace n0 stride hadamard i =
    if hadamard then
        at (stride - 2 + i) orderY * n0

    else
        i * n0


deinterleave : Int -> Int -> Bool -> Array Float -> Array Float
deinterleave n0 stride hadamard x =
    List.foldl
        (\( i, j ) tmp -> Array.set (hadamardPlace n0 stride hadamard i + j) (atF (j * stride + i) x) tmp)
        x
        (List.concatMap (\i -> List.map (\j -> ( i, j )) (List.range 0 (n0 - 1))) (List.range 0 (stride - 1)))


interleave : Int -> Int -> Bool -> Array Float -> Array Float
interleave n0 stride hadamard x =
    List.foldl
        (\( i, j ) tmp -> Array.set (j * stride + i) (atF (hadamardPlace n0 stride hadamard i + j) x) tmp)
        x
        (List.concatMap (\i -> List.map (\j -> ( i, j )) (List.range 0 (n0 - 1))) (List.range 0 (stride - 1)))


fracMul16 : Int -> Int -> Int
fracMul16 a b =
    Bitwise.shiftRightBy 15 (16384 + toInt16 a * toInt16 b)


toInt16 : Int -> Int
toInt16 v =
    modBy 65536 (v + 32768) - 32768


bitexactCos : Int -> Int
bitexactCos x =
    let
        x2 : Int
        x2 =
            Bitwise.shiftRightBy 13 (4096 + x * x)
    in
    1 + (32767 - x2) + fracMul16 x2 (-7651 + fracMul16 x2 (8277 + fracMul16 -626 x2))


bitexactLog2tan : Int -> Int -> Int
bitexactLog2tan isin icos =
    let
        lc : Int
        lc =
            ilog icos

        ls : Int
        ls =
            ilog isin

        c : Int
        c =
            icos * pow2 (15 - lc)

        s : Int
        s =
            isin * pow2 (15 - ls)
    in
    (ls - lc) * 2048 + fracMul16 s (fracMul16 s -2597 + 7932) - fracMul16 c (fracMul16 c -2597 + 7932)


isqrt : Int -> Int
isqrt n =
    let
        r : Int
        r =
            floor (sqrt (toFloat n))
    in
    if (r + 1) * (r + 1) <= n then
        r + 1

    else if r * r > n then
        r - 1

    else
        r


computeQn : Int -> Int -> Int -> Int -> Int
computeQn n b offset pulseCap =
    let
        n2 : Int
        n2 =
            2 * n - 1

        qb : Int
        qb =
            min 64 (min (b - pulseCap - 32) ((b + n2 * offset) // n2))
    in
    if qb < 4 then
        1

    else
        let
            qn : Int
            qn =
                Bitwise.shiftRightBy
                    (14 - Bitwise.shiftRightBy 3 qb)
                    (at
                        (Bitwise.and qb 7)
                        (FlatArray.fromList [ 16384, 17866, 19483, 21247, 23170, 25267, 27554, 30048 ])
                    )
        in
        Bitwise.shiftLeftBy 1 (Bitwise.shiftRightBy 1 (qn + 1))


type alias Split =
    { imid : Int, iside : Int, delta : Int, itheta : Int, qalloc : Int, b : Int, fill : Int }


computeTheta : BandInfo -> Int -> Int -> Int -> Int -> Int -> Int -> Ctx -> ( Split, Ctx )
computeTheta info n b blocks blocks0 lm fill ctx =
    let
        pulseCap : Int
        pulseCap =
            at info.i logN + lm * 8

        qn : Int
        qn =
            computeQn n b (Bitwise.shiftRightBy 1 pulseCap - 4) pulseCap

        tell : Int
        tell =
            ecTellFrac ctx.ec

        ( itheta, ec2 ) =
            if qn /= 1 then
                (if blocks0 > 1 then
                    ecUint (qn + 1) ctx.ec

                 else
                    let
                        half : Int
                        half =
                            Bitwise.shiftRightBy 1 qn

                        ft : Int
                        ft =
                            (half + 1) * (half + 1)

                        ( fm, ec3 ) =
                            decodeEc ft ctx.ec
                    in
                    if fm < Bitwise.shiftRightBy 1 (half * (half + 1)) then
                        let
                            t : Int
                            t =
                                Bitwise.shiftRightBy 1 (isqrt (8 * fm + 1) - 1)

                            fl : Int
                            fl =
                                Bitwise.shiftRightBy 1 (t * (t + 1))
                        in
                        ( t, ecUpdate fl (fl + t + 1) ft ec3 )

                    else
                        let
                            t : Int
                            t =
                                Bitwise.shiftRightBy 1 (2 * (qn + 1) - isqrt (8 * (ft - fm - 1) + 1))

                            fl : Int
                            fl =
                                ft - Bitwise.shiftRightBy 1 ((qn + 1 - t) * (qn + 2 - t))
                        in
                        ( t, ecUpdate fl (fl + qn + 1 - t) ft ec3 )
                )
                    |> Tuple.mapFirst (\t -> t * 16384 // qn)

            else
                ( 0, ctx.ec )

        qalloc : Int
        qalloc =
            ecTellFrac ec2 - tell

        mask : Int
        mask =
            Bitwise.shiftLeftBy blocks 1 - 1

        split : Split
        split =
            if itheta == 0 then
                { imid = 32767
                , iside = 0
                , delta = -16384
                , itheta = 0
                , qalloc = qalloc
                , b = b - qalloc
                , fill = Bitwise.and fill mask
                }

            else if itheta == 16384 then
                { imid = 0
                , iside = 32767
                , delta = 16384
                , itheta = itheta
                , qalloc = qalloc
                , b = b - qalloc
                , fill = Bitwise.and fill (Bitwise.shiftLeftBy blocks mask)
                }

            else
                let
                    imid : Int
                    imid =
                        bitexactCos itheta

                    iside : Int
                    iside =
                        bitexactCos (16384 - itheta)
                in
                { imid = imid
                , iside = iside
                , delta = fracMul16 ((n - 1) * 128) (bitexactLog2tan iside imid)
                , itheta = itheta
                , qalloc = qalloc
                , b = b - qalloc
                , fill = fill
                }
    in
    ( split, { ctx | ec = ec2 } )


cacheAt : Int -> Int -> Int -> Int
cacheAt lm i k =
    at (at ((lm + 1) * 21 + i) cacheIndex + k) cacheBits


bits2pulses : Int -> Int -> Int -> Int
bits2pulses i lm bits0 =
    let
        bits : Int
        bits =
            bits0 - 1

        ( lo, hi ) =
            List.foldl
                (\_ ( low, high ) ->
                    let
                        mid : Int
                        mid =
                            Bitwise.shiftRightBy 1 (low + high + 1)
                    in
                    if cacheAt lm i mid >= bits then
                        ( low, mid )

                    else
                        ( mid, high )
                )
                ( 0, cacheAt lm i 0 )
                (List.range 1 6)
    in
    if
        bits
            - (if lo == 0 then
                -1

               else
                cacheAt lm i lo
              )
            <= cacheAt lm i hi
            - bits
    then
        lo

    else
        hi


pulses2bits : Int -> Int -> Int -> Int
pulses2bits i lm q =
    if q == 0 then
        0

    else
        cacheAt lm i q + 1


getPulses : Int -> Int
getPulses q =
    if q < 8 then
        q

    else
        Bitwise.shiftLeftBy (Bitwise.shiftRightBy 3 q - 1) (8 + Bitwise.and q 7)


quantPartition :
    BandInfo
    -> Int
    -> Int
    -> Int
    -> Maybe (Array Float)
    -> Int
    -> Float
    -> Int
    -> Ctx
    -> ( Int, Array Float, Ctx )
quantPartition info n b blocks lowband lm gain fill ctx =
    if lm /= -1 && b > cacheAt lm info.i (cacheAt lm info.i 0) + 12 && n > 2 then
        let
            half : Int
            half =
                n // 2

            lm2 : Int
            lm2 =
                lm - 1

            fill1 : Int
            fill1 =
                if blocks == 1 then
                    Bitwise.or (Bitwise.and fill 1) (Bitwise.shiftLeftBy 1 fill)

                else
                    fill

            blocks2 : Int
            blocks2 =
                Bitwise.shiftRightBy 1 (blocks + 1)

            ( sp, ctx2 ) =
                computeTheta info half b blocks2 blocks lm2 fill1 ctx

            mid : Float
            mid =
                toFloat sp.imid / 32768

            side : Float
            side =
                toFloat sp.iside / 32768

            delta : Int
            delta =
                if blocks > 1 && Bitwise.and sp.itheta 16383 /= 0 then
                    if sp.itheta > 8192 then
                        sp.delta - Bitwise.shiftRightBy (4 - lm2) sp.delta

                    else
                        min 0 (sp.delta + Bitwise.shiftRightBy (5 - lm2) (half * 8))

                else
                    sp.delta

            mbits : Int
            mbits =
                max 0 (min sp.b ((sp.b - delta) // 2))

            sbits : Int
            sbits =
                sp.b - mbits

            ctx3 : Ctx
            ctx3 =
                { ctx2 | remaining = ctx2.remaining - sp.qalloc }

            lowbandHigh : Maybe (Array Float)
            lowbandHigh =
                Maybe.map (Array.slice half n) lowband

            rebalance0 : Int
            rebalance0 =
                ctx3.remaining
        in
        if mbits >= sbits then
            let
                ( cm1, x, ctx4 ) =
                    quantPartition info half mbits blocks2 lowband lm2 (gain * mid) sp.fill ctx3

                rebalance : Int
                rebalance =
                    mbits - (rebalance0 - ctx4.remaining)

                sbits2 : Int
                sbits2 =
                    if rebalance > 24 && sp.itheta /= 0 then
                        sbits + rebalance - 24

                    else
                        sbits

                ( cm2, y, ctx5 ) =
                    quantPartition
                        info
                        half
                        sbits2
                        blocks2
                        lowbandHigh
                        lm2
                        (gain * side)
                        (Bitwise.shiftRightBy blocks2 sp.fill)
                        ctx4
            in
            ( Bitwise.or cm1 (Bitwise.shiftLeftBy (Bitwise.shiftRightBy 1 blocks) cm2), Array.append x y, ctx5 )

        else
            let
                ( cm2, y, ctx4 ) =
                    quantPartition
                        info
                        half
                        sbits
                        blocks2
                        lowbandHigh
                        lm2
                        (gain * side)
                        (Bitwise.shiftRightBy blocks2 sp.fill)
                        ctx3

                rebalance : Int
                rebalance =
                    sbits - (rebalance0 - ctx4.remaining)

                mbits2 : Int
                mbits2 =
                    if rebalance > 24 && sp.itheta /= 16384 then
                        mbits + rebalance - 24

                    else
                        mbits

                ( cm1, x, ctx5 ) =
                    quantPartition info half mbits2 blocks2 lowband lm2 (gain * mid) sp.fill ctx4
            in
            ( Bitwise.or cm1 (Bitwise.shiftLeftBy (Bitwise.shiftRightBy 1 blocks) cm2), Array.append x y, ctx5 )

    else
        let
            q0 : Int
            q0 =
                bits2pulses info.i lm b

            ( q, remaining ) =
                fitPulses 64 info.i lm q0 (ctx.remaining - pulses2bits info.i lm q0)
        in
        if q /= 0 then
            let
                ( cm, x, ec2 ) =
                    unquantPulses n (getPulses q) info.spread blocks gain ctx.ec
            in
            ( cm, x, { ctx | ec = ec2, remaining = remaining } )

        else
            let
                mask : Int
                mask =
                    Bitwise.shiftLeftBy blocks 1 - 1

                fill2 : Int
                fill2 =
                    Bitwise.and fill mask

                ctx2 : Ctx
                ctx2 =
                    { ctx | remaining = remaining }
            in
            if fill2 == 0 then
                ( 0, Array.repeat n 0, ctx2 )

            else
                let
                    ( values, seed ) =
                        List.foldl
                            (\j ( done, s ) ->
                                let
                                    s2 : Int
                                    s2 =
                                        lcg s
                                in
                                case lowband of
                                    Just low ->
                                        ( (atF j low
                                            + (if Bitwise.and s2 32768 /= 0 then
                                                1 / 256

                                               else
                                                -1 / 256
                                              )
                                          )
                                            :: done
                                        , s2
                                        )

                                    Nothing ->
                                        ( toFloat (floor (toFloat (toInt32 s2) / 1048576)) :: done, s2 )
                            )
                            ( [], ctx.seed )
                            (List.range 0 (n - 1))
                in
                ( case lowband of
                    Just _ ->
                        fill2

                    Nothing ->
                        mask
                , renormalise gain (Array.fromList (List.reverse values))
                , { ctx2 | seed = seed }
                )


toInt32 : Int -> Int
toInt32 v =
    if v >= 2147483648 then
        v - 4294967296

    else
        v


{-| Fewer pulses while they cost more bits than are left.
-}
fitPulses : Int -> Int -> Int -> Int -> Int -> ( Int, Int )
fitPulses steps i lm q remaining =
    if steps > 0 && remaining < 0 && q > 0 then
        fitPulses (steps - 1) i lm (q - 1) (remaining + pulses2bits i lm q - pulses2bits i lm (q - 1))

    else
        ( q, remaining )


bitInterleave : FlatArray Int
bitInterleave =
    FlatArray.fromList [ 0, 1, 1, 1, 2, 3, 3, 3, 2, 3, 3, 3, 2, 3, 3, 3 ]


bitDeinterleave : FlatArray Int
bitDeinterleave =
    FlatArray.fromList [ 0, 3, 12, 15, 48, 51, 60, 63, 192, 195, 204, 207, 240, 243, 252, 255 ]


{-| A band's numbers, and those the next bands fold from (when asked for).
-}
quantBand :
    BandInfo
    -> Int
    -> Int
    -> Int
    -> Maybe (Array Float)
    -> Int
    -> Bool
    -> Int
    -> Ctx
    -> ( Int, ( Array Float, Maybe (Array Float) ), Ctx )
quantBand info n b blocks0 lowband0 lm wantOut fill0 ctx =
    if n == 1 then
        let
            ( sign, ctx2 ) =
                if ctx.remaining >= 8 then
                    let
                        ( bit, ec2 ) =
                            ecBits 1 ctx.ec
                    in
                    ( bit, { ctx | ec = ec2, remaining = ctx.remaining - 8 } )

                else
                    ( 0, ctx )

            x : Array Float
            x =
                Array.fromList
                    [ if sign == 1 then
                        -1

                      else
                        1
                    ]
        in
        ( 1
        , ( x
          , if wantOut then
                Just x

            else
                Nothing
          )
        , ctx2
        )

    else
        let
            longBlocks : Bool
            longBlocks =
                blocks0 == 1

            recombine : Int
            recombine =
                max 0 info.tfChange

            -- Recombining the lowband's blocks.
            ( lowband1, fill1 ) =
                List.foldl
                    (\k ( low, fill ) ->
                        ( Maybe.map (haar1 (Bitwise.shiftRightBy k n) (pow2 k)) low
                        , Bitwise.or
                            (at (Bitwise.and fill 15) bitInterleave)
                            (Bitwise.shiftLeftBy 2 (at (Bitwise.shiftRightBy 4 fill) bitInterleave))
                        )
                    )
                    ( lowband0, fill0 )
                    (List.range 0 (recombine - 1))

            nB1 : Int
            nB1 =
                Bitwise.shiftLeftBy recombine (n // blocks0)

            blocks1 : Int
            blocks1 =
                Bitwise.shiftRightBy recombine blocks0

            -- Dividing in time.
            divide :
                Int
                -> ( Maybe (Array Float), ( Int, Int, Int ), ( Int, Int ) )
                -> ( Maybe (Array Float), ( Int, Int, Int ), ( Int, Int ) )
            divide steps ( low, ( fill, blocks, nB ), ( timeDivide, tfChange ) ) =
                if steps > 0 && Bitwise.and nB 1 == 0 && tfChange < 0 then
                    divide (steps - 1)
                        ( Maybe.map (haar1 nB blocks) low
                        , ( Bitwise.or fill (Bitwise.shiftLeftBy blocks fill), blocks * 2, nB // 2 )
                        , ( timeDivide + 1, tfChange + 1 )
                        )

                else
                    ( low, ( fill, blocks, nB ), ( timeDivide, tfChange ) )

            ( lowband2, ( fill2, blocksB, nB0 ), ( timeDivide2, _ ) ) =
                divide 8 ( lowband1, ( fill1, blocks1, nB1 ), ( 0, info.tfChange ) )

            lowband3 : Maybe (Array Float)
            lowband3 =
                if blocksB > 1 then
                    Maybe.map
                        (deinterleave
                            (Bitwise.shiftRightBy recombine nB0)
                            (Bitwise.shiftLeftBy recombine blocksB)
                            longBlocks
                        )
                        lowband2

                else
                    lowband2

            ( cm0, x0, ctx2 ) =
                quantPartition info n b blocksB lowband3 lm 1 fill2 ctx

            x1 : Array Float
            x1 =
                if blocksB > 1 then
                    interleave
                        (Bitwise.shiftRightBy recombine nB0)
                        (Bitwise.shiftLeftBy recombine blocksB)
                        longBlocks
                        x0

                else
                    x0

            ( x2, cm1, blocksC ) =
                List.foldl
                    (\_ ( x, cm, ( blocks, nB ) ) ->
                        let
                            blocksHalf : Int
                            blocksHalf =
                                blocks // 2
                        in
                        ( haar1 (nB * 2) blocksHalf x
                        , Bitwise.or cm (Bitwise.shiftRightBy blocksHalf cm)
                        , ( blocksHalf, nB * 2 )
                        )
                    )
                    ( x1, cm0, ( blocksB, nB0 ) )
                    (List.range 1 timeDivide2)
                    |> (\( x, cm, ( blocks, _ ) ) -> ( x, cm, blocks ))

            ( x3, cm2 ) =
                List.foldl
                    (\k ( x, cm ) -> ( haar1 (Bitwise.shiftRightBy k n) (pow2 k) x, at cm bitDeinterleave ))
                    ( x2, cm1 )
                    (List.range 0 (recombine - 1))

            blocksD : Int
            blocksD =
                Bitwise.shiftLeftBy recombine blocksC
        in
        ( Bitwise.and cm2 (Bitwise.shiftLeftBy blocksD 1 - 1)
        , ( x3
          , if wantOut then
                Just (Array.map (\v -> sqrt (toFloat n) * v) x3)

            else
                Nothing
          )
        , ctx2
        )


{-| Every band's normalised numbers (quant_all_bands), and their collapse masks.
-}
quantAllBands : Int -> Bool -> Int -> Array Int -> Allocation -> Int -> Int -> Ctx -> ( Array Float, Array Int, Ctx )
quantAllBands end isTransient spread tfRes allocation totalBits lm ctx0 =
    let
        m : Int
        m =
            pow2 lm

        pulses : Array Int
        pulses =
            allocation.pulses

        codedBands : Int
        codedBands =
            allocation.codedBands

        blocks : Int
        blocks =
            if isTransient then
                m

            else
                1

        step :
            Int
            ->
                { x : Array Float
                , norm : Array Float
                , masks : Array Int
                , ctx : Ctx
                , balance : Int
                , lowbandOffset : Int
                , updateLowband : Bool
                }
            ->
                { x : Array Float
                , norm : Array Float
                , masks : Array Int
                , ctx : Ctx
                , balance : Int
                , lowbandOffset : Int
                , updateLowband : Bool
                }
        step i s =
            let
                n : Int
                n =
                    m * bandWidth i

                start : Int
                start =
                    m * band i

                tell : Int
                tell =
                    ecTellFrac s.ctx.ec

                balance : Int
                balance =
                    if i /= 0 then
                        s.balance - tell

                    else
                        s.balance

                remaining : Int
                remaining =
                    totalBits - tell - 1

                b : Int
                b =
                    if i <= codedBands - 1 then
                        max 0 (min 16383 (min (remaining + 1) (getI i pulses + balance // min 3 (codedBands - i))))

                    else
                        0

                lowbandOffset : Int
                lowbandOffset =
                    if (start - n >= 0 || i == 1) && (s.updateLowband || s.lowbandOffset == 0) then
                        i

                    else
                        s.lowbandOffset

                tfChange : Int
                tfChange =
                    getI i tfRes

                ( effective, foldMask ) =
                    if lowbandOffset /= 0 && (spread /= 3 || blocks > 1 || tfChange < 0) then
                        let
                            eff : Int
                            eff =
                                max 0 (m * band lowbandOffset - n)

                            foldStart : Int
                            foldStart =
                                doDown lowbandOffset (\k -> m * band k > eff) lowbandOffset

                            foldEnd : Int
                            foldEnd =
                                List.foldl
                                    (\k found ->
                                        if found == k && k < i && m * band k < eff + n then
                                            k + 1

                                        else
                                            found
                                    )
                                    lowbandOffset
                                    (List.range lowbandOffset i)
                        in
                        ( Just eff
                        , List.foldl
                            (\k mask -> Bitwise.or mask (getI k s.masks))
                            0
                            (List.range foldStart (max foldStart (foldEnd - 1)))
                        )

                    else
                        ( Nothing, Bitwise.shiftLeftBy blocks 1 - 1 )

                last : Bool
                last =
                    i == end - 1

                ( cm, ( xBand, out ), ctx2 ) =
                    quantBand { i = i, spread = spread, tfChange = tfChange }
                        n
                        b
                        blocks
                        (Maybe.map (\eff -> Array.slice eff (eff + n) s.norm) effective)
                        lm
                        (not last)
                        foldMask
                        (withRemaining remaining s.ctx)
            in
            { x = spliceInto start xBand s.x
            , norm =
                case out of
                    Just o ->
                        spliceInto start o s.norm

                    Nothing ->
                        s.norm
            , masks = Array.set i cm s.masks
            , ctx = ctx2
            , balance = balance + getI i pulses + tell
            , lowbandOffset = lowbandOffset
            , updateLowband = b > n * 8
            }

        result :
            { x : Array Float
            , norm : Array Float
            , masks : Array Int
            , ctx : Ctx
            , balance : Int
            , lowbandOffset : Int
            , updateLowband : Bool
            }
        result =
            List.foldl step
                { x = Array.repeat (120 * m) 0
                , norm = Array.repeat (m * band 20) 0
                , masks = Array.repeat bandCount 0
                , ctx = ctx0
                , balance = allocation.balance
                , lowbandOffset = 0
                , updateLowband = True
                }
                (List.range 0 (end - 1))
    in
    ( result.x, result.masks, result.ctx )


withRemaining : Int -> Ctx -> Ctx
withRemaining remaining ctx =
    { ctx | remaining = remaining }


spliceInto : Int -> Array Float -> Array Float -> Array Float
spliceInto start part whole =
    Array.foldl (\v ( i, w ) -> ( i + 1, Array.set i v w )) ( start, whole ) part |> Tuple.second


antiCollapse :
    Int
    -> Int
    -> Array Int
    -> Array Float
    -> Array Float
    -> Array Float
    -> Array Int
    -> Int
    -> Array Float
    -> Array Float
antiCollapse end lm masks energy last1 last2 pulses seed0 x0 =
    List.foldl
        (\i ( x, seed ) ->
            let
                n0 : Int
                n0 =
                    bandWidth i

                depth : Int
                depth =
                    Bitwise.shiftRightBy lm ((1 + getI i pulses) // n0)

                thresh : Float
                thresh =
                    0.5 * 2 ^ (-0.125 * toFloat depth)

                sqrt1 : Float
                sqrt1 =
                    1 / sqrt (toFloat (n0 * pow2 lm))

                ediff : Float
                ediff =
                    max 0 (atF i energy - min (atF i last1) (atF i last2))

                r0 : Float
                r0 =
                    2 * 2 ^ -ediff

                r : Float
                r =
                    min thresh
                        (if lm == 3 then
                            r0 * 1.41421356

                         else
                            r0
                        )
                        * sqrt1

                start : Int
                start =
                    band i * pow2 lm

                ( filled, seed2, changed ) =
                    List.foldl
                        (\k ( y, s, ch ) ->
                            if Bitwise.and (getI i masks) (Bitwise.shiftLeftBy k 1) == 0 then
                                List.foldl
                                    (\j ( y2, s2, _ ) ->
                                        let
                                            s3 : Int
                                            s3 =
                                                lcg s2
                                        in
                                        ( Array.set (start + j * pow2 lm + k)
                                            (if Bitwise.and s3 32768 /= 0 then
                                                r

                                             else
                                                -r
                                            )
                                            y2
                                        , s3
                                        , True
                                        )
                                    )
                                    ( y, s, ch )
                                    (List.range 0 (n0 - 1))

                            else
                                ( y, s, ch )
                        )
                        ( x, seed, False )
                        (List.range 0 (pow2 lm - 1))
            in
            if changed then
                ( spliceInto start (renormalise 1 (Array.slice start (start + n0 * pow2 lm) filled)) filled, seed2 )

            else
                ( filled, seed2 )
        )
        ( x0, seed0 )
        (List.range 0 (end - 1))
        |> Tuple.first



-- SYNTHESIS (celt_decoder.c, mdct.c, celt.c)


{-| exp(-2 pi i k / 480), for every Fourier transform size used (60 to 480).
-}
twiddles : FlatArray Float
twiddles =
    FlatArray.initialize 960
        (\i ->
            let
                angle : Float
                angle =
                    -2 * pi * toFloat (i // 2) / 480
            in
            if modBy 2 i == 0 then
                cos angle

            else
                sin angle
        )


factorsOf : Int -> List Int
factorsOf n =
    case n of
        480 ->
            [ 4, 4, 2, 3, 5 ]

        240 ->
            [ 4, 4, 3, 5 ]

        120 ->
            [ 4, 2, 3, 5 ]

        _ ->
            [ 4, 3, 5 ]


{-| The Fourier transform of the complex numbers (re, im), by splitting it into `factors`.
-}
fourier : List Int -> List ( Float, Float ) -> List ( Float, Float )
fourier factors xs =
    case factors of
        p :: rest ->
            let
                n : Int
                n =
                    List.length xs

                m : Int
                m =
                    n // p

                indexed : Array ( Float, Float )
                indexed =
                    Array.fromList xs

                subs : Array (Array ( Float, Float ))
                subs =
                    Array.initialize p
                        (\r ->
                            Array.fromList
                                (fourier
                                    rest
                                    (List.map
                                        (\j -> Array.get (j * p + r) indexed |> Maybe.withDefault ( 0, 0 ))
                                        (List.range 0 (m - 1))
                                    )
                                )
                        )

                scale : Int
                scale =
                    480 // n
            in
            List.map
                (\k ->
                    List.foldl
                        (\r ( sumRe, sumIm ) ->
                            let
                                ( yr, yi ) =
                                    Array.get r subs
                                        |> Maybe.andThen (Array.get (modBy m k))
                                        |> Maybe.withDefault ( 0, 0 )

                                t : Int
                                t =
                                    modBy 480 (r * k * scale)

                                c : Float
                                c =
                                    FlatArray.get (2 * t) twiddles |> Maybe.withDefault 1

                                s : Float
                                s =
                                    FlatArray.get (2 * t + 1) twiddles |> Maybe.withDefault 0
                            in
                            ( sumRe + yr * c - yi * s, sumIm + yr * s + yi * c )
                        )
                        ( 0, 0 )
                        (List.range 0 (p - 1))
                )
                (List.range 0 (n - 1))

        [] ->
            xs


{-| One block's inverse MDCT (clt_mdct_backward): `half` numbers, each `stride` apart in `freq` from
`first`, overlapped into the history from `outAt`.
-}
inverseMdct : Array Float -> Int -> Int -> Int -> Int -> Array Float -> Array Float
inverseMdct freq first stride half outAt history =
    let
        size : Int
        size =
            2 * half

        quarter : Int
        quarter =
            half // 2

        trig : Int -> Float
        trig i =
            cos (2 * pi * (toFloat i + 0.125) / toFloat size)

        input : Int -> Float
        input k =
            atF (first + stride * k) freq

        rotated : List ( Float, Float )
        rotated =
            List.map
                (\i ->
                    let
                        x1 : Float
                        x1 =
                            input (2 * i)

                        x2 : Float
                        x2 =
                            input (half - 1 - 2 * i)

                        yr : Float
                        yr =
                            x2 * trig i + x1 * trig (quarter + i)

                        yi : Float
                        yi =
                            x1 * trig i - x2 * trig (quarter + i)
                    in
                    ( yi, yr )
                )
                (List.range 0 (quarter - 1))

        transformed : Array ( Float, Float )
        transformed =
            Array.fromList (fourier (factorsOf quarter) rotated)

        -- The post-rotation, as two numbers for each complex result.
        out : Array Float
        out =
            List.foldl
                (\k y ->
                    let
                        ( zr, zi ) =
                            Array.get k transformed |> Maybe.withDefault ( 0, 0 )

                        re : Float
                        re =
                            zi

                        im : Float
                        im =
                            zr
                    in
                    y
                        |> Array.set (2 * k) (re * trig k + im * trig (quarter + k))
                        |> Array.set (2 * (quarter - 1 - k) + 1) (re * trig (quarter + k) - im * trig k)
                )
                (Array.repeat half 0)
                (List.range 0 (quarter - 1))

        written : Array Float
        written =
            spliceInto (outAt + overlap // 2) out history

        w : Int -> Float
        w i =
            FlatArray.get i window |> Maybe.withDefault 0
    in
    -- Mirrored on both sides, for the overlap with the block before.
    List.foldl
        (\i h ->
            let
                x1 : Float
                x1 =
                    atF (outAt + overlap - 1 - i) h

                x2 : Float
                x2 =
                    atF (outAt + i) h
            in
            h
                |> Array.set (outAt + i) (w (overlap - 1 - i) * x2 - w i * x1)
                |> Array.set (outAt + overlap - 1 - i) (w i * x2 + w (overlap - 1 - i) * x1)
        )
        written
        (List.range 0 (overlap // 2 - 1))


{-| The MDCT (clt_mdct_forward) of `2 * half` samples from `start`, of which the first and last quarter of the overlap
are left out: `half` numbers.
-}
forwardMdct : Int -> Int -> FlatArray Float -> Array Float
forwardMdct half start samples =
    let
        quarter : Int
        quarter =
            half // 2

        trig : Int -> Float
        trig i =
            cos (2 * pi * (toFloat i + 0.125) / toFloat (2 * half))

        x : Int -> Float
        x i =
            FlatArray.get (start + i) samples |> Maybe.withDefault 0

        w : Int -> Float
        w i =
            FlatArray.get i window |> Maybe.withDefault 0

        folded : Int -> ( Float, Float )
        folded i =
            let
                up : Int
                up =
                    overlap // 2 + 2 * i

                down : Int
                down =
                    half - 1 + overlap // 2 - 2 * i

                fromEnd : Int
                fromEnd =
                    i - (quarter - overlap // 4)
            in
            if i < overlap // 4 then
                ( w (overlap // 2 - 1 - 2 * i) * x (up + half) + w (overlap // 2 + 2 * i) * x down
                , w (overlap // 2 + 2 * i) * x up - w (overlap // 2 - 1 - 2 * i) * x (down - half)
                )

            else if fromEnd < 0 then
                ( x down, x up )

            else
                ( w (overlap - 1 - 2 * fromEnd) * x down - w (2 * fromEnd) * x (up - half)
                , w (overlap - 1 - 2 * fromEnd) * x up + w (2 * fromEnd) * x (down + half)
                )

        rotated : List ( Float, Float )
        rotated =
            List.map
                (\i ->
                    let
                        ( re, im ) =
                            folded i
                    in
                    ( (re * trig i - im * trig (quarter + i)) / toFloat quarter
                    , (im * trig i + re * trig (quarter + i)) / toFloat quarter
                    )
                )
                (List.range 0 (quarter - 1))

        transformed : Array ( Float, Float )
        transformed =
            Array.fromList (fourier (factorsOf quarter) rotated)

        at2 : Int -> ( Float, Float )
        at2 i =
            Array.get i transformed |> Maybe.withDefault ( 0, 0 )
    in
    Array.initialize half
        (\k ->
            if Bitwise.and k 1 == 0 then
                let
                    ( re, im ) =
                        at2 (k // 2)
                in
                im * trig (quarter + k // 2) - re * trig (k // 2)

            else
                let
                    i : Int
                    i =
                        (half - 1 - k) // 2

                    ( re, im ) =
                        at2 i
                in
                re * trig (quarter + i) + im * trig i
        )


{-| The pitch postfilter (comb_filter), in place over `n` samples from `at`.
-}
combFilter : Int -> Int -> Int -> Int -> Float -> Float -> Int -> Int -> Array Float -> Array Float
combFilter start n t0in t1in g0 g1 tapset0 tapset1 history =
    if g0 == 0 && g1 == 0 then
        history

    else
        let
            t0 : Int
            t0 =
                max t0in 15

            t1 : Int
            t1 =
                max t1in 15

            gains : Int -> ( Float, Float, Float )
            gains tapset =
                case tapset of
                    0 ->
                        ( 0.306640625, 0.2170410156, 0.1296386719 )

                    1 ->
                        ( 0.4638671875, 0.2680664062, 0 )

                    _ ->
                        ( 0.7998046875, 0.1000976562, 0 )

            ( a0, a1, a2 ) =
                gains tapset0

            ( b0, b1, b2 ) =
                gains tapset1

            ( g00, g01, g02 ) =
                ( g0 * a0, g0 * a1, g0 * a2 )

            ( g10, g11, g12 ) =
                ( g1 * b0, g1 * b1, g1 * b2 )

            fade : Int
            fade =
                if g0 == g1 && t0 == t1 && tapset0 == tapset1 then
                    0

                else
                    overlap

            x : Int -> Array Float -> Float
            x i h =
                atF (start + i) h

            clamp : Float -> Float
            clamp v =
                max -300000000 (min 300000000 v)

            faded : Array Float
            faded =
                List.foldl
                    (\i h ->
                        let
                            wi : Float
                            wi =
                                FlatArray.get i window |> Maybe.withDefault 0

                            f : Float
                            f =
                                wi * wi
                        in
                        Array.set (start + i)
                            (clamp
                                (x i h
                                    + (1 - f)
                                    * g00
                                    * x (i - t0) h
                                    + (1 - f)
                                    * g01
                                    * (x (i - t0 + 1) h + x (i - t0 - 1) h)
                                    + (1 - f)
                                    * g02
                                    * (x (i - t0 + 2) h + x (i - t0 - 2) h)
                                    + f
                                    * g10
                                    * x (i - t1) h
                                    + f
                                    * g11
                                    * (x (i - t1 + 1) h + x (i - t1 - 1) h)
                                    + f
                                    * g12
                                    * (x (i - t1 + 2) h + x (i - t1 - 2) h)
                                )
                            )
                            h
                    )
                    history
                    (List.range 0 (fade - 1))
        in
        if g1 == 0 then
            faded

        else
            List.foldl
                (\i h ->
                    Array.set (start + i)
                        (clamp
                            (x i h
                                + g10
                                * x (i - t1) h
                                + g11
                                * (x (i - t1 + 1) h + x (i - t1 - 1) h)
                                + g12
                                * (x (i - t1 + 2) h + x (i - t1 - 2) h)
                            )
                        )
                        h
                )
                faded
                (List.range fade (n - 1))



-- A FRAME (celt_decode_with_ec)


{-| The most eighths of bits a band can use (init_caps).
-}
caps : Int -> Array Int
caps lm =
    Array.initialize
        bandCount
        (\i -> Bitwise.shiftRightBy 2 ((at (21 * 2 * lm + i) cacheCaps + 64) * bandWidth i * pow2 lm))


decodeFrame : Int -> Int -> FlatArray Int -> Decoder -> ( List Float, Decoder )
decodeFrame lm end bytes state =
    let
        m : Int
        m =
            pow2 lm

        n : Int
        n =
            120 * m

        len : Int
        len =
            FlatArray.length bytes
    in
    if len <= 1 then
        -- A lost frame: silence, for now.
        ( List.repeat n 0, state )

    else
        let
            ec0 : Ec
            ec0 =
                ecInit bytes

            totalBits : Int
            totalBits =
                len * 8

            tell0 : Int
            tell0 =
                ecTell ec0

            ( silence, ec1 ) =
                if tell0 >= totalBits then
                    ( True, ec0 )

                else if tell0 == 1 then
                    ecBitLogp 15 ec0

                else
                    ( False, ec0 )

            ( ec2, tell2 ) =
                if silence then
                    ( { ec1 | totalBits = ec1.totalBits + len * 8 - ecTell ec1 }, len * 8 )

                else
                    ( ec1, tell0 )

            ( ( pitch, gain, tapset ), ec3, tell3 ) =
                if tell2 + 16 <= totalBits then
                    let
                        ( on, ecA ) =
                            ecBitLogp 1 ec2
                    in
                    if on then
                        let
                            ( octave, ecB ) =
                                ecUint 6 ecA

                            ( low, ecC ) =
                                ecBits (4 + octave) ecB

                            ( qg, ecD ) =
                                ecBits 3 ecC

                            ( tap, ecE ) =
                                if ecTell ecD + 2 <= totalBits then
                                    ecIcdf [ 2, 1, 0 ] 2 ecD

                                else
                                    ( 0, ecD )
                        in
                        ( ( Bitwise.shiftLeftBy octave 16 + low - 1, 0.09375 * toFloat (qg + 1), tap )
                        , ecE
                        , ecTell ecE
                        )

                    else
                        ( ( 0, 0, 0 ), ecA, ecTell ecA )

                else
                    ( ( 0, 0, 0 ), ec2, tell2 )

            ( isTransient, ec4, tell4 ) =
                if lm > 0 && tell3 + 3 <= totalBits then
                    let
                        ( t, ecA ) =
                            ecBitLogp 3 ec3
                    in
                    ( t, ecA, ecTell ecA )

                else
                    ( False, ec3, tell3 )

            ( intra, ec5 ) =
                if tell4 + 3 <= totalBits then
                    ecBitLogp 3 ec4

                else
                    ( False, ec4 )

            ( coarse, ec6 ) =
                coarseEnergy lm end intra ec5 state.bandEnergy

            ( tfRes, ec7 ) =
                decodeTf end isTransient lm ec6

            ( spread, ec8 ) =
                if ecTell ec7 + 4 <= totalBits then
                    ecIcdf [ 25, 23, 2, 0 ] 5 ec7

                else
                    ( 2, ec7 )

            cap : Array Int
            cap =
                caps lm

            -- Extra bits asked for in some bands (dynalloc).
            ( offsets, ( totalBits8, ec9 ) ) =
                List.foldl
                    (\i ( done, ( total, ec, logp ) ) ->
                        let
                            width : Int
                            width =
                                bandWidth i * m

                            quanta : Int
                            quanta =
                                min (width * 8) (max 48 width)

                            boostLoop : Int -> ( Int, Int, Ec ) -> Int -> ( Int, Int, Ec )
                            boostLoop steps ( boost, t, e ) loopLogp =
                                if steps > 0 && ecTellFrac e + loopLogp * 8 < t && boost < getI i cap then
                                    let
                                        ( flag, e2 ) =
                                            ecBitLogp loopLogp e
                                    in
                                    if flag then
                                        boostLoop (steps - 1) ( boost + quanta, t - quanta, e2 ) 1

                                    else
                                        ( boost, t, e2 )

                                else
                                    ( boost, t, e )

                            ( boosted, total2, ec2b ) =
                                boostLoop 1000 ( 0, total, ec ) logp
                        in
                        ( Array.push boosted done
                        , ( total2
                          , ec2b
                          , if boosted > 0 then
                                max 2 (logp - 1)

                            else
                                logp
                          )
                        )
                    )
                    ( Array.empty, ( totalBits * 8, ec8, 6 ) )
                    (List.range 0 (end - 1))
                    |> (\( done, ( total, ec, _ ) ) -> ( done, ( total, ec ) ))

            ( allocTrim, ec10 ) =
                if ecTellFrac ec9 + 48 <= totalBits8 then
                    ecIcdf [ 126, 124, 119, 109, 87, 41, 19, 9, 4, 2, 0 ] 7 ec9

                else
                    ( 5, ec9 )

            bits0 : Int
            bits0 =
                len * 64 - ecTellFrac ec10 - 1

            antiCollapseRsv : Int
            antiCollapseRsv =
                if isTransient && lm >= 2 && bits0 >= (lm + 2) * 8 then
                    8

                else
                    0

            ( allocation, ec11 ) =
                computeAllocation end offsets cap allocTrim (bits0 - antiCollapseRsv) lm ec10

            ( fine, ec12 ) =
                fineEnergy end allocation.fineQuant ec11 coarse

            history : Array Float
            history =
                -- What the C's OPUS_MOVE leaves: the end keeps what was there.
                Array.append
                    (Array.slice n (historySize + overlap) state.history)
                    (Array.slice (historySize + overlap - n) (historySize + overlap) state.history)

            ( x, masks, ctx ) =
                quantAllBands
                    end
                    isTransient
                    spread
                    tfRes
                    allocation
                    (len * 64 - antiCollapseRsv)
                    lm
                    { ec = ec12, remaining = 0, seed = state.seed }

            ( antiCollapseOn, ec13 ) =
                if antiCollapseRsv > 0 then
                    ecBits 1 ctx.ec

                else
                    ( 0, ctx.ec )

            ( energy, ec14 ) =
                energyFinalise end allocation.fineQuant allocation.finePriority (len * 8 - ecTell ec13) ec13 fine

            xFinal : Array Float
            xFinal =
                if antiCollapseOn == 1 then
                    antiCollapse end lm masks energy state.lastEnergy state.lastEnergy2 allocation.pulses ctx.seed x

                else
                    x

            bandEnergy : Array Float
            bandEnergy =
                if silence then
                    Array.repeat bandCount -28

                else
                    energy

            -- denormalise_bands
            freq : Array Float
            freq =
                if silence then
                    Array.repeat n 0

                else
                    List.foldl
                        (\i f ->
                            let
                                g : Float
                                g =
                                    2 ^ min 32 (atF i bandEnergy + (FlatArray.get i eMeans |> Maybe.withDefault 0))
                            in
                            List.foldl
                                (\j f2 -> Array.set j (atF j xFinal * g) f2)
                                f
                                (List.range (m * band i) (m * band (i + 1) - 1))
                        )
                        (Array.repeat n 0)
                        (List.range 0 (end - 1))

            outAt : Int
            outAt =
                historySize - n

            ( blocks, blockSize ) =
                if isTransient then
                    ( m, 120 )

                else
                    ( 1, n )

            synthesized : Array Float
            synthesized =
                List.foldl
                    (\b h -> inverseMdct freq b blocks blockSize (outAt + blockSize * b) h)
                    history
                    (List.range 0 (blocks - 1))
                    |> Array.map (\v -> max -300000000 (min 300000000 v))

            periodOld : Int
            periodOld =
                max state.postfilterPeriodOld 15

            period : Int
            period =
                max state.postfilterPeriod 15

            filtered : Array Float
            filtered =
                synthesized
                    |> combFilter
                        outAt
                        120
                        periodOld
                        period
                        state.postfilterGainOld
                        state.postfilterGain
                        state.postfilterTapsetOld
                        state.postfilterTapset
                    |> (\h ->
                            if lm /= 0 then
                                combFilter
                                    (outAt + 120)
                                    (n - 120)
                                    period
                                    pitch
                                    state.postfilterGain
                                    gain
                                    state.postfilterTapset
                                    tapset
                                    h

                            else
                                h
                       )

            ( lastEnergy, lastEnergy2 ) =
                if isTransient then
                    ( Array.indexedMap (\i e -> min e (atF i bandEnergy)) state.lastEnergy, state.lastEnergy2 )

                else
                    ( bandEnergy, state.lastEnergy )

            outside : Int -> Bool
            outside i =
                i >= end

            ( samples, deemphasis ) =
                List.foldl
                    (\j ( done, mem ) ->
                        let
                            tmp : Float
                            tmp =
                                atF (outAt + j) filtered + 1.0e-30 + mem
                        in
                        ( tmp / 32768 :: done, 0.8500061 * tmp )
                    )
                    ( [], state.deemphasis )
                    (List.range 0 (n - 1))
        in
        ( List.reverse samples
        , { history = filtered
          , bandEnergy =
                Array.indexedMap
                    (\i e ->
                        if outside i then
                            0

                        else
                            e
                    )
                    bandEnergy
          , lastEnergy =
                Array.indexedMap
                    (\i e ->
                        if outside i then
                            -28

                        else
                            e
                    )
                    lastEnergy
          , lastEnergy2 =
                Array.indexedMap
                    (\i e ->
                        if outside i then
                            -28

                        else
                            e
                    )
                    lastEnergy2
          , postfilterPeriod = pitch
          , postfilterGain = gain
          , postfilterTapset = tapset
          , postfilterPeriodOld =
                if lm /= 0 then
                    pitch

                else
                    state.postfilterPeriod
          , postfilterGainOld =
                if lm /= 0 then
                    gain

                else
                    state.postfilterGain
          , postfilterTapsetOld =
                if lm /= 0 then
                    tapset

                else
                    state.postfilterTapset
          , deemphasis = deemphasis
          , seed = ec14.rng
          }
        )
