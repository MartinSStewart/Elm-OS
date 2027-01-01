module Sha256 exposing (hex, hkdf, hmacSha256)

{-| SHA-256 (FIPS 180-4), with HMAC-SHA256 (RFC 2104) and HKDF-SHA256 (RFC 5869), which turn
at-chat's X25519 shared secret into an AES key (AtChat/Encryption.elm). Used for the keys of assets: tools/assets/gen.js names each file of
elm/assets by the SHA-256 of its bytes, and the Code app writes the same keys for
pictures that aren't committed yet (Drawing.elm).

Bitwise is 32-bit in JavaScript (and gives negative numbers) but 64-bit in eco's native
code, so every word is brought back to 0 to 2^32 - 1 (`u32`) after each step that could
leave it outside, and the two agree.

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Hex


{-| The SHA-256 of the bytes, as 64 lowercase hex digits.
-}
hex : Bytes -> String
hex bytes =
    hashWords bytes
        |> List.map (\word -> String.padLeft 8 '0' (Hex.toString word))
        |> String.concat


{-| The SHA-256 of the bytes: 32 bytes (for HMAC and HKDF, below).
-}
digest : Bytes -> Bytes
digest bytes =
    hashWords bytes
        |> List.map (Bytes.Encode.unsignedInt32 Bytes.BE)
        |> Bytes.Encode.sequence
        |> Bytes.Encode.encode


hashWords : Bytes -> List Int
hashWords bytes =
    let
        length : Int
        length =
            Bytes.width bytes

        -- 0x80, then zeros up to 8 bytes short of a multiple of 64, then the length in bits.
        zeros : Int
        zeros =
            modBy 64 (55 - length)

        padded : Bytes
        padded =
            Bytes.Encode.encode
                (Bytes.Encode.sequence
                    [ Bytes.Encode.bytes bytes
                    , Bytes.Encode.unsignedInt8 128
                    , Bytes.Encode.sequence (List.repeat zeros (Bytes.Encode.unsignedInt8 0))
                    , Bytes.Encode.unsignedInt32 Bytes.BE (length // 536870912)
                    , Bytes.Encode.unsignedInt32 Bytes.BE (modBy 536870912 length * 8)
                    ]
                )

        blocks : Int
        blocks =
            Bytes.width padded // 64

        state : State
        state =
            Bytes.Decode.decode
                (Bytes.Decode.loop ( blocks, initial )
                    (\( left, hash ) ->
                        if left <= 0 then
                            Bytes.Decode.succeed (Bytes.Decode.Done hash)

                        else
                            Bytes.Decode.map (\words -> Bytes.Decode.Loop ( left - 1, compress words hash )) block
                    )
                )
                padded
                |> Maybe.withDefault initial
    in
    [ state.a, state.b, state.c, state.d, state.e, state.f, state.g, state.h ]


type alias State =
    { a : Int, b : Int, c : Int, d : Int, e : Int, f : Int, g : Int, h : Int }


initial : State
initial =
    { a = 0x6A09E667
    , b = 0xBB67AE85
    , c = 0x3C6EF372
    , d = 0xA54FF53A
    , e = 0x510E527F
    , f = 0x9B05688C
    , g = 0x1F83D9AB
    , h = 0x5BE0CD19
    }


{-| A block's 16 words.
-}
block : Bytes.Decode.Decoder (List Int)
block =
    Bytes.Decode.loop ( 16, [] )
        (\( left, words ) ->
            if left <= 0 then
                Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse words))

            else
                Bytes.Decode.map
                    (\word -> Bytes.Decode.Loop ( left - 1, word :: words ))
                    (Bytes.Decode.unsignedInt32 Bytes.BE)
        )


u32 : Int -> Int
u32 n =
    modBy 4294967296 n


rotr : Int -> Int -> Int
rotr n x =
    Bitwise.or (Bitwise.shiftRightZfBy n x) (Bitwise.shiftLeftBy (32 - n) x)
        |> Bitwise.and 0xFFFFFFFF
        |> u32


xor3 : Int -> Int -> Int -> Int
xor3 x y z =
    u32 (Bitwise.xor x (Bitwise.xor y z))


{-| The 64 words of the message schedule.
-}
schedule : List Int -> Array Int
schedule words =
    let
        extend : Int -> Array Int -> Array Int
        extend i scheduled =
            if i >= 64 then
                scheduled

            else
                let
                    at : Int -> Int
                    at j =
                        Array.get j scheduled |> Maybe.withDefault 0

                    fifteenBack : Int
                    fifteenBack =
                        at (i - 15)

                    twoBack : Int
                    twoBack =
                        at (i - 2)

                    mixedOlder : Int
                    mixedOlder =
                        xor3 (rotr 7 fifteenBack) (rotr 18 fifteenBack) (Bitwise.shiftRightZfBy 3 fifteenBack)

                    mixedRecent : Int
                    mixedRecent =
                        xor3 (rotr 17 twoBack) (rotr 19 twoBack) (Bitwise.shiftRightZfBy 10 twoBack)
                in
                extend (i + 1) (Array.push (u32 (at (i - 16) + mixedOlder + at (i - 7) + mixedRecent)) scheduled)
    in
    extend 16 (Array.fromList words)


compress : List Int -> State -> State
compress words start =
    let
        allWords : Array Int
        allWords =
            schedule words

        round : Int -> State -> State
        round i vars =
            if i >= 64 then
                vars

            else
                let
                    sumE : Int
                    sumE =
                        xor3 (rotr 6 vars.e) (rotr 11 vars.e) (rotr 25 vars.e)

                    ch : Int
                    ch =
                        u32
                            (Bitwise.xor
                                (Bitwise.and vars.e vars.f)
                                (Bitwise.and (u32 (Bitwise.complement vars.e)) vars.g)
                            )

                    temp : Int
                    temp =
                        vars.h
                            + sumE
                            + ch
                            + (Array.get i k |> Maybe.withDefault 0)
                            + (Array.get i allWords |> Maybe.withDefault 0)

                    sumA : Int
                    sumA =
                        xor3 (rotr 2 vars.a) (rotr 13 vars.a) (rotr 22 vars.a)

                    maj : Int
                    maj =
                        xor3 (Bitwise.and vars.a vars.b) (Bitwise.and vars.a vars.c) (Bitwise.and vars.b vars.c)
                in
                round (i + 1)
                    { a = u32 (temp + sumA + maj)
                    , b = vars.a
                    , c = vars.b
                    , d = vars.c
                    , e = u32 (vars.d + temp)
                    , f = vars.e
                    , g = vars.f
                    , h = vars.g
                    }

        done : State
        done =
            round 0 start
    in
    { a = u32 (start.a + done.a)
    , b = u32 (start.b + done.b)
    , c = u32 (start.c + done.c)
    , d = u32 (start.d + done.d)
    , e = u32 (start.e + done.e)
    , f = u32 (start.f + done.f)
    , g = u32 (start.g + done.g)
    , h = u32 (start.h + done.h)
    }


k : Array Int
k =
    Array.fromList
        [ 0x428A2F98
        , 0x71374491
        , 0xB5C0FBCF
        , 0xE9B5DBA5
        , 0x3956C25B
        , 0x59F111F1
        , 0x923F82A4
        , 0xAB1C5ED5
        , 0xD807AA98
        , 0x12835B01
        , 0x243185BE
        , 0x550C7DC3
        , 0x72BE5D74
        , 0x80DEB1FE
        , 0x9BDC06A7
        , 0xC19BF174
        , 0xE49B69C1
        , 0xEFBE4786
        , 0x0FC19DC6
        , 0x240CA1CC
        , 0x2DE92C6F
        , 0x4A7484AA
        , 0x5CB0A9DC
        , 0x76F988DA
        , 0x983E5152
        , 0xA831C66D
        , 0xB00327C8
        , 0xBF597FC7
        , 0xC6E00BF3
        , 0xD5A79147
        , 0x06CA6351
        , 0x14292967
        , 0x27B70A85
        , 0x2E1B2138
        , 0x4D2C6DFC
        , 0x53380D13
        , 0x650A7354
        , 0x766A0ABB
        , 0x81C2C92E
        , 0x92722C85
        , 0xA2BFE8A1
        , 0xA81A664B
        , 0xC24B8B70
        , 0xC76C51A3
        , 0xD192E819
        , 0xD6990624
        , 0xF40E3585
        , 0x106AA070
        , 0x19A4C116
        , 0x1E376C08
        , 0x2748774C
        , 0x34B0BCB5
        , 0x391C0CB3
        , 0x4ED8AA4A
        , 0x5B9CCA4F
        , 0x682E6FF3
        , 0x748F82EE
        , 0x78A5636F
        , 0x84C87814
        , 0x8CC70208
        , 0x90BEFFFA
        , 0xA4506CEB
        , 0xBEF9A3F7
        , 0xC67178F2
        ]


{-| HMAC-SHA256 of the message under the key: 32 bytes.
-}
hmacSha256 : Bytes -> Bytes -> Bytes
hmacSha256 key message =
    let
        -- A key longer than a block is hashed first, then every key is padded to a block.
        blockKey : List Int
        blockKey =
            (if Bytes.width key > 64 then
                toList (digest key)

             else
                toList key
            )
                |> (\list -> list ++ List.repeat (64 - List.length list) 0)

        padded : Int -> Bytes.Encode.Encoder
        padded pad =
            List.map (\byte -> Bytes.Encode.unsignedInt8 (Bitwise.xor byte pad)) blockKey |> Bytes.Encode.sequence

        inner : Bytes
        inner =
            digest (Bytes.Encode.encode (Bytes.Encode.sequence [ padded 0x36, Bytes.Encode.bytes message ]))
    in
    digest (Bytes.Encode.encode (Bytes.Encode.sequence [ padded 0x5C, Bytes.Encode.bytes inner ]))


{-| HKDF-SHA256: 32 bytes of key from the input key material, a salt and an info string.
(One block of output, as much as an AES-256 key needs.)
-}
hkdf : { salt : Bytes, info : Bytes } -> Bytes -> Bytes
hkdf { salt, info } keyMaterial =
    hmacSha256
        (hmacSha256 salt keyMaterial)
        (Bytes.Encode.encode (Bytes.Encode.sequence [ Bytes.Encode.bytes info, Bytes.Encode.unsignedInt8 1 ]))


toList : Bytes -> List Int
toList bytes =
    Bytes.Decode.decode
        (Bytes.Decode.loop ( Bytes.width bytes, [] )
            (\( left, list ) ->
                if left <= 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse list))

                else
                    Bytes.Decode.map (\byte -> Bytes.Decode.Loop ( left - 1, byte :: list )) Bytes.Decode.unsignedInt8
            )
        )
        bytes
        |> Maybe.withDefault []
