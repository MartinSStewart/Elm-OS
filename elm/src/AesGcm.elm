module AesGcm exposing (Key, decrypt, encrypt, key, toHexForTests)

{-| AES-256-GCM (FIPS 197, NIST SP 800-38D) with a 12-byte IV and a 16-byte tag: what
at-chat's website encrypts end-to-end messages and attachments with (AtChat/Encryption.elm),
done in Elm instead of the browser's crypto API.

Words are 32 bits. Bitwise is 32-bit (and signed) in JavaScript but 64-bit in eco's native
code, so every word is brought back to 0 to 2^32 - 1 (`u32`) after each step that could
leave it outside, and the two agree.

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Hex


{-| An expanded AES-256 key and its GHASH key.
-}
type Key
    = Key { roundKeys : Array Int, hashKey : Block }


{-| Four words, the first the most significant.
-}
type alias Block =
    { w0 : Int, w1 : Int, w2 : Int, w3 : Int }


{-| A key from 32 bytes.
-}
key : Bytes -> Maybe Key
key bytes =
    if Bytes.width bytes /= 32 then
        Nothing

    else
        let
            roundKeys : Array Int
            roundKeys =
                expandKey (wordsOf bytes)
        in
        Just (Key { roundKeys = roundKeys, hashKey = encryptBlock roundKeys zero })


{-| The 12-byte IV followed by the ciphertext and the tag: the layout at-chat sends.
-}
encrypt : Key -> Bytes -> Bytes -> Bytes
encrypt (Key k) iv plaintext =
    let
        ivWords : List Int
        ivWords =
            wordsOf iv

        ciphertext : List Int
        ciphertext =
            crypt k.roundKeys ivWords (bytesOf plaintext)
    in
    Bytes.Encode.encode
        (Bytes.Encode.sequence
            [ Bytes.Encode.bytes iv
            , List.map Bytes.Encode.unsignedInt8 ciphertext |> Bytes.Encode.sequence
            , encodeBlock (tag k ivWords ciphertext)
            ]
        )


{-| The plaintext of what `encrypt` makes, or Nothing if it was changed or the key is wrong.
-}
decrypt : Key -> Bytes -> Maybe Bytes
decrypt (Key k) data =
    let
        all : List Int
        all =
            bytesOf data

        length : Int
        length =
            List.length all - 28
    in
    if length < 0 then
        Nothing

    else
        let
            ivWords : List Int
            ivWords =
                List.take 12 all |> wordsOfList

            ciphertext : List Int
            ciphertext =
                List.drop 12 all |> List.take length

            given : List Int
            given =
                List.drop (12 + length) all
        in
        if bytesOfBlock (tag k ivWords ciphertext) == given then
            crypt k.roundKeys ivWords ciphertext
                |> List.map Bytes.Encode.unsignedInt8
                |> Bytes.Encode.sequence
                |> Bytes.Encode.encode
                |> Just

        else
            Nothing



-- GCM


{-| The data XORed with the counter blocks, which start at 2 (1 is the tag's).
-}
crypt : Array Int -> List Int -> List Int -> List Int
crypt roundKeys ivWords data =
    cryptHelp roundKeys (counterBlock ivWords 2) data []


cryptHelp : Array Int -> Block -> List Int -> List (List Int) -> List Int
cryptHelp roundKeys counter data done =
    case data of
        [] ->
            List.concat (List.reverse done)

        _ ->
            let
                stream : List Int
                stream =
                    bytesOfBlock (encryptBlock roundKeys counter)

                chunk : List Int
                chunk =
                    List.take 16 data
            in
            cryptHelp
                roundKeys
                { counter | w3 = u32 (counter.w3 + 1) }
                (List.drop 16 data)
                (List.map2 Bitwise.xor chunk stream :: done)


counterBlock : List Int -> Int -> Block
counterBlock ivWords counter =
    case ivWords of
        [ a, b, c ] ->
            { w0 = a, w1 = b, w2 = c, w3 = counter }

        _ ->
            zero


tag : { roundKeys : Array Int, hashKey : Block } -> List Int -> List Int -> Block
tag k ivWords ciphertext =
    let
        length : Int
        length =
            List.length ciphertext * 8

        hashed : Block
        hashed =
            ghash k.hashKey zero ciphertext
                |> xorBlock { w0 = 0, w1 = 0, w2 = length // 4294967296, w3 = modBy 4294967296 length }
                |> multiply k.hashKey
    in
    xorBlock hashed (encryptBlock k.roundKeys (counterBlock ivWords 1))


ghash : Block -> Block -> List Int -> Block
ghash hashKey sum data =
    case data of
        [] ->
            sum

        _ ->
            let
                chunk : List Int
                chunk =
                    List.take 16 data
            in
            ghash
                hashKey
                (multiply
                    hashKey
                    (xorBlock sum (wordsOfList (chunk ++ List.repeat (16 - List.length chunk) 0) |> blockOf))
                )
                (List.drop 16 data)


{-| Multiplication in GF(2^128) with GCM's bit order (SP 800-38D, algorithm 1).
-}
multiply : Block -> Block -> Block
multiply y x =
    multiplyHelp 0 x zero y


multiplyHelp : Int -> Block -> Block -> Block -> Block
multiplyHelp bit x z v =
    if bit >= 128 then
        z

    else
        let
            word : Int
            word =
                case bit // 32 of
                    0 ->
                        x.w0

                    1 ->
                        x.w1

                    2 ->
                        x.w2

                    _ ->
                        x.w3

            set : Bool
            set =
                Bitwise.and (Bitwise.shiftRightZfBy (31 - modBy 32 bit) word) 1 == 1

            shifted : Block
            shifted =
                { w0 = Bitwise.shiftRightZfBy 1 v.w0
                , w1 = u32 (Bitwise.or (Bitwise.shiftRightZfBy 1 v.w1) (Bitwise.shiftLeftBy 31 (Bitwise.and v.w0 1)))
                , w2 = u32 (Bitwise.or (Bitwise.shiftRightZfBy 1 v.w2) (Bitwise.shiftLeftBy 31 (Bitwise.and v.w1 1)))
                , w3 = u32 (Bitwise.or (Bitwise.shiftRightZfBy 1 v.w3) (Bitwise.shiftLeftBy 31 (Bitwise.and v.w2 1)))
                }
        in
        multiplyHelp
            (bit + 1)
            x
            (if set then
                xorBlock z v

             else
                z
            )
            (if Bitwise.and v.w3 1 == 1 then
                { shifted | w0 = u32 (Bitwise.xor shifted.w0 0xE1000000) }

             else
                shifted
            )



-- AES


expandKey : List Int -> Array Int
expandKey keyWords =
    List.range 8 59
        |> List.foldl
            (\i words ->
                let
                    previous : Int
                    previous =
                        Array.get (i - 1) words |> Maybe.withDefault 0

                    temp : Int
                    temp =
                        if modBy 8 i == 0 then
                            u32 (Bitwise.xor (subWord (rotWord previous)) (Bitwise.shiftLeftBy 24 (rcon (i // 8))))

                        else if modBy 8 i == 4 then
                            subWord previous

                        else
                            previous
                in
                Array.push (u32 (Bitwise.xor (Array.get (i - 8) words |> Maybe.withDefault 0) temp)) words
            )
            (Array.fromList keyWords)


rcon : Int -> Int
rcon i =
    case i of
        1 ->
            0x01

        2 ->
            0x02

        3 ->
            0x04

        4 ->
            0x08

        5 ->
            0x10

        6 ->
            0x20

        _ ->
            0x40


rotWord : Int -> Int
rotWord word =
    u32 (Bitwise.or (Bitwise.shiftLeftBy 8 word) (Bitwise.shiftRightZfBy 24 word))


subWord : Int -> Int
subWord word =
    u32
        (Bitwise.or
            (Bitwise.or (Bitwise.shiftLeftBy 24 (sub (byteOf 3 word))) (Bitwise.shiftLeftBy 16 (sub (byteOf 2 word))))
            (Bitwise.or (Bitwise.shiftLeftBy 8 (sub (byteOf 1 word))) (sub (byteOf 0 word)))
        )


{-| Byte n of a word, 0 the least significant.
-}
byteOf : Int -> Int -> Int
byteOf n word =
    Bitwise.and (Bitwise.shiftRightZfBy (8 * n) word) 0xFF


encryptBlock : Array Int -> Block -> Block
encryptBlock roundKeys input =
    let
        roundKey : Int -> Int
        roundKey i =
            Array.get i roundKeys |> Maybe.withDefault 0

        addRoundKey : Int -> Block -> Block
        addRoundKey index s =
            { w0 = u32 (Bitwise.xor s.w0 (roundKey (4 * index)))
            , w1 = u32 (Bitwise.xor s.w1 (roundKey (4 * index + 1)))
            , w2 = u32 (Bitwise.xor s.w2 (roundKey (4 * index + 2)))
            , w3 = u32 (Bitwise.xor s.w3 (roundKey (4 * index + 3)))
            }

        column : Int -> Int -> Int -> Int -> Int
        column a b c d =
            Bitwise.xor
                (Bitwise.xor (table0 (byteOf 3 a)) (table1 (byteOf 2 b)))
                (Bitwise.xor (table2 (byteOf 1 c)) (table3 (byteOf 0 d)))

        round : Int -> Block -> Block
        round r s =
            if r >= 14 then
                -- The last round has no MixColumns.
                addRoundKey 14
                    { w0 = lastColumn s.w0 s.w1 s.w2 s.w3
                    , w1 = lastColumn s.w1 s.w2 s.w3 s.w0
                    , w2 = lastColumn s.w2 s.w3 s.w0 s.w1
                    , w3 = lastColumn s.w3 s.w0 s.w1 s.w2
                    }

            else
                round (r + 1)
                    (addRoundKey r
                        { w0 = column s.w0 s.w1 s.w2 s.w3
                        , w1 = column s.w1 s.w2 s.w3 s.w0
                        , w2 = column s.w2 s.w3 s.w0 s.w1
                        , w3 = column s.w3 s.w0 s.w1 s.w2
                        }
                    )
    in
    round 1 (addRoundKey 0 input)


lastColumn : Int -> Int -> Int -> Int -> Int
lastColumn a b c d =
    u32
        (Bitwise.or
            (Bitwise.or (Bitwise.shiftLeftBy 24 (sub (byteOf 3 a))) (Bitwise.shiftLeftBy 16 (sub (byteOf 2 b))))
            (Bitwise.or (Bitwise.shiftLeftBy 8 (sub (byteOf 1 c))) (sub (byteOf 0 d)))
        )


sub : Int -> Int
sub byte =
    Array.get byte sbox |> Maybe.withDefault 0


{-| SubBytes and MixColumns of a byte in the first row: 2s, s, s, 3s.
-}
tableA : Array Int
tableA =
    Array.map
        (\s ->
            let
                twice : Int
                twice =
                    if s < 128 then
                        2 * s

                    else
                        Bitwise.xor (2 * s - 256) 0x1B
            in
            u32
                (Bitwise.or
                    (Bitwise.or (Bitwise.shiftLeftBy 24 twice) (Bitwise.shiftLeftBy 16 s))
                    (Bitwise.or (Bitwise.shiftLeftBy 8 s) (Bitwise.xor twice s))
                )
        )
        sbox


tableB : Array Int
tableB =
    Array.map (rotateRight 8) tableA


tableC : Array Int
tableC =
    Array.map (rotateRight 16) tableA


tableD : Array Int
tableD =
    Array.map (rotateRight 24) tableA


table0 : Int -> Int
table0 i =
    Array.get i tableA |> Maybe.withDefault 0


table1 : Int -> Int
table1 i =
    Array.get i tableB |> Maybe.withDefault 0


table2 : Int -> Int
table2 i =
    Array.get i tableC |> Maybe.withDefault 0


table3 : Int -> Int
table3 i =
    Array.get i tableD |> Maybe.withDefault 0


rotateRight : Int -> Int -> Int
rotateRight n word =
    u32 (Bitwise.or (Bitwise.shiftRightZfBy n word) (Bitwise.shiftLeftBy (32 - n) word))


sbox : Array Int
sbox =
    Array.fromList
        [ 0x63
        , 0x7C
        , 0x77
        , 0x7B
        , 0xF2
        , 0x6B
        , 0x6F
        , 0xC5
        , 0x30
        , 0x01
        , 0x67
        , 0x2B
        , 0xFE
        , 0xD7
        , 0xAB
        , 0x76
        , 0xCA
        , 0x82
        , 0xC9
        , 0x7D
        , 0xFA
        , 0x59
        , 0x47
        , 0xF0
        , 0xAD
        , 0xD4
        , 0xA2
        , 0xAF
        , 0x9C
        , 0xA4
        , 0x72
        , 0xC0
        , 0xB7
        , 0xFD
        , 0x93
        , 0x26
        , 0x36
        , 0x3F
        , 0xF7
        , 0xCC
        , 0x34
        , 0xA5
        , 0xE5
        , 0xF1
        , 0x71
        , 0xD8
        , 0x31
        , 0x15
        , 0x04
        , 0xC7
        , 0x23
        , 0xC3
        , 0x18
        , 0x96
        , 0x05
        , 0x9A
        , 0x07
        , 0x12
        , 0x80
        , 0xE2
        , 0xEB
        , 0x27
        , 0xB2
        , 0x75
        , 0x09
        , 0x83
        , 0x2C
        , 0x1A
        , 0x1B
        , 0x6E
        , 0x5A
        , 0xA0
        , 0x52
        , 0x3B
        , 0xD6
        , 0xB3
        , 0x29
        , 0xE3
        , 0x2F
        , 0x84
        , 0x53
        , 0xD1
        , 0x00
        , 0xED
        , 0x20
        , 0xFC
        , 0xB1
        , 0x5B
        , 0x6A
        , 0xCB
        , 0xBE
        , 0x39
        , 0x4A
        , 0x4C
        , 0x58
        , 0xCF
        , 0xD0
        , 0xEF
        , 0xAA
        , 0xFB
        , 0x43
        , 0x4D
        , 0x33
        , 0x85
        , 0x45
        , 0xF9
        , 0x02
        , 0x7F
        , 0x50
        , 0x3C
        , 0x9F
        , 0xA8
        , 0x51
        , 0xA3
        , 0x40
        , 0x8F
        , 0x92
        , 0x9D
        , 0x38
        , 0xF5
        , 0xBC
        , 0xB6
        , 0xDA
        , 0x21
        , 0x10
        , 0xFF
        , 0xF3
        , 0xD2
        , 0xCD
        , 0x0C
        , 0x13
        , 0xEC
        , 0x5F
        , 0x97
        , 0x44
        , 0x17
        , 0xC4
        , 0xA7
        , 0x7E
        , 0x3D
        , 0x64
        , 0x5D
        , 0x19
        , 0x73
        , 0x60
        , 0x81
        , 0x4F
        , 0xDC
        , 0x22
        , 0x2A
        , 0x90
        , 0x88
        , 0x46
        , 0xEE
        , 0xB8
        , 0x14
        , 0xDE
        , 0x5E
        , 0x0B
        , 0xDB
        , 0xE0
        , 0x32
        , 0x3A
        , 0x0A
        , 0x49
        , 0x06
        , 0x24
        , 0x5C
        , 0xC2
        , 0xD3
        , 0xAC
        , 0x62
        , 0x91
        , 0x95
        , 0xE4
        , 0x79
        , 0xE7
        , 0xC8
        , 0x37
        , 0x6D
        , 0x8D
        , 0xD5
        , 0x4E
        , 0xA9
        , 0x6C
        , 0x56
        , 0xF4
        , 0xEA
        , 0x65
        , 0x7A
        , 0xAE
        , 0x08
        , 0xBA
        , 0x78
        , 0x25
        , 0x2E
        , 0x1C
        , 0xA6
        , 0xB4
        , 0xC6
        , 0xE8
        , 0xDD
        , 0x74
        , 0x1F
        , 0x4B
        , 0xBD
        , 0x8B
        , 0x8A
        , 0x70
        , 0x3E
        , 0xB5
        , 0x66
        , 0x48
        , 0x03
        , 0xF6
        , 0x0E
        , 0x61
        , 0x35
        , 0x57
        , 0xB9
        , 0x86
        , 0xC1
        , 0x1D
        , 0x9E
        , 0xE1
        , 0xF8
        , 0x98
        , 0x11
        , 0x69
        , 0xD9
        , 0x8E
        , 0x94
        , 0x9B
        , 0x1E
        , 0x87
        , 0xE9
        , 0xCE
        , 0x55
        , 0x28
        , 0xDF
        , 0x8C
        , 0xA1
        , 0x89
        , 0x0D
        , 0xBF
        , 0xE6
        , 0x42
        , 0x68
        , 0x41
        , 0x99
        , 0x2D
        , 0x0F
        , 0xB0
        , 0x54
        , 0xBB
        , 0x16
        ]



-- WORDS AND BYTES


u32 : Int -> Int
u32 n =
    modBy 4294967296 n


zero : Block
zero =
    { w0 = 0, w1 = 0, w2 = 0, w3 = 0 }


xorBlock : Block -> Block -> Block
xorBlock a b =
    { w0 = u32 (Bitwise.xor a.w0 b.w0)
    , w1 = u32 (Bitwise.xor a.w1 b.w1)
    , w2 = u32 (Bitwise.xor a.w2 b.w2)
    , w3 = u32 (Bitwise.xor a.w3 b.w3)
    }


blockOf : List Int -> Block
blockOf words =
    case words of
        [ a, b, c, d ] ->
            { w0 = a, w1 = b, w2 = c, w3 = d }

        _ ->
            zero


encodeBlock : Block -> Bytes.Encode.Encoder
encodeBlock block =
    [ block.w0, block.w1, block.w2, block.w3 ]
        |> List.map (Bytes.Encode.unsignedInt32 Bytes.BE)
        |> Bytes.Encode.sequence


bytesOfBlock : Block -> List Int
bytesOfBlock block =
    [ block.w0, block.w1, block.w2, block.w3 ]
        |> List.concatMap (\word -> [ byteOf 3 word, byteOf 2 word, byteOf 1 word, byteOf 0 word ])


bytesOf : Bytes -> List Int
bytesOf bytes =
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


wordsOf : Bytes -> List Int
wordsOf bytes =
    wordsOfList (bytesOf bytes)


{-| Big-endian words from bytes, four at a time.
-}
wordsOfList : List Int -> List Int
wordsOfList list =
    case list of
        a :: b :: c :: d :: rest ->
            u32 (a * 16777216 + b * 65536 + c * 256 + d) :: wordsOfList rest

        _ ->
            []


{-| Lowercase hex of the bytes (for tests).
-}
toHexForTests : Bytes -> String
toHexForTests bytes =
    bytesOf bytes |> List.map (\byte -> String.padLeft 2 '0' (Hex.toString byte)) |> String.concat
