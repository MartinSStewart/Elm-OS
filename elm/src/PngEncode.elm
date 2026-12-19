module PngEncode exposing (encode)

{-| Writes pictures as PNG files (<https://www.w3.org/TR/png-3/>): 8-bit RGBA, not
interlaced, no filters, so any PNG reader (Png.elm, a browser, GitHub) shows them.

The pixel data is compressed with deflate's fixed Huffman codes, and the only repeats it
looks for are the ones drawings are full of: a run of pixels the same as the one to their
left, or the same as the ones above them. That makes flat colours and blank space nearly
free, and costs a pixel or so for each change of colour.

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes, Endianness(..))
import Bytes.Decode as BD
import Bytes.Encode as BE
import Image exposing (Pixels)


{-| The PNG file of the pixels (each 0xRRGGBBAA, row by row).
-}
encode : Pixels -> Bytes
encode picture =
    let
        header : Bytes
        header =
            BE.encode
                (BE.sequence
                    [ BE.unsignedInt32 BE picture.width
                    , BE.unsignedInt32 BE picture.height
                    , BE.unsignedInt8 8
                    , BE.unsignedInt8 6
                    , BE.unsignedInt8 0
                    , BE.unsignedInt8 0
                    , BE.unsignedInt8 0
                    ]
                )
    in
    BE.encode
        (BE.sequence
            [ BE.sequence (List.map BE.unsignedInt8 [ 137, 80, 78, 71, 13, 10, 26, 10 ])
            , chunk "IHDR" header
            , chunk "IDAT" (zlib picture)
            , chunk "IEND" (BE.encode (BE.sequence []))
            ]
        )


chunk : String -> Bytes -> BE.Encoder
chunk kind data =
    let
        typed : Bytes
        typed =
            BE.encode (BE.sequence [ BE.string kind, BE.bytes data ])
    in
    BE.sequence
        [ BE.unsignedInt32 BE (Bytes.width data)
        , BE.bytes typed
        , BE.unsignedInt32 BE (crc32 typed)
        ]



-- CRC-32 (Bitwise is 32-bit in JavaScript and 64-bit natively: `u32` makes them agree)


u32 : Int -> Int
u32 n =
    modBy 4294967296 n


crcTable : Array Int
crcTable =
    Array.initialize 256
        (\n ->
            List.foldl
                (\_ c ->
                    if Bitwise.and c 1 == 1 then
                        u32 (Bitwise.xor 0xEDB88320 (Bitwise.shiftRightZfBy 1 c))

                    else
                        Bitwise.shiftRightZfBy 1 c
                )
                n
                (List.range 1 8)
        )


crc32 : Bytes -> Int
crc32 bytes =
    BD.decode
        (BD.loop ( Bytes.width bytes, 0xFFFFFFFF )
            (\( left, c ) ->
                if left <= 0 then
                    BD.succeed (BD.Done c)

                else
                    BD.map
                        (\byte ->
                            BD.Loop
                                ( left - 1
                                , u32
                                    (Bitwise.xor
                                        (Array.get (Bitwise.and (Bitwise.xor c byte) 255) crcTable |> Maybe.withDefault 0)
                                        (Bitwise.shiftRightZfBy 8 c)
                                    )
                                )
                        )
                        BD.unsignedInt8
            )
        )
        bytes
        |> Maybe.withDefault 0xFFFFFFFF
        |> (\c -> u32 (Bitwise.xor c 0xFFFFFFFF))



-- ZLIB AND DEFLATE


{-| Bits on their way out, first bit lowest (as deflate packs them): `pending` holds
`count` of them (fewer than 8 between writes), `out` the bytes so far, last first.
-}
type alias Writer =
    { pending : Int
    , count : Int
    , out : List Int
    }


writeBits : Int -> Int -> Writer -> Writer
writeBits width value writer =
    flush
        { writer
            | pending = writer.pending + value * (2 ^ writer.count)
            , count = writer.count + width
        }


flush : Writer -> Writer
flush writer =
    if writer.count >= 8 then
        flush
            { pending = writer.pending // 256
            , count = writer.count - 8
            , out = modBy 256 writer.pending :: writer.out
            }

    else
        writer


{-| Zero bits up to the end of the byte.
-}
toByte : Writer -> Writer
toByte writer =
    writeBits (modBy 8 (8 - writer.count)) 0 writer


{-| A Huffman code, which deflate writes first bit highest.
-}
writeCode : Int -> Int -> Writer -> Writer
writeCode width code writer =
    writeBits width (reverseBits width code 0) writer


reverseBits : Int -> Int -> Int -> Int
reverseBits width code reversed =
    if width <= 0 then
        reversed

    else
        reverseBits (width - 1) (code // 2) (reversed * 2 + modBy 2 code)


{-| A literal byte or a length's symbol (0 to 287), in the fixed Huffman code.
-}
writeSymbol : Int -> Writer -> Writer
writeSymbol symbol writer =
    if symbol < 144 then
        writeCode 8 (0x30 + symbol) writer

    else if symbol < 256 then
        writeCode 9 (0x0190 + symbol - 144) writer

    else if symbol < 280 then
        writeCode 7 (symbol - 256) writer

    else
        writeCode 8 (0xC0 + symbol - 280) writer


lengthBases : List ( Int, Int )
lengthBases =
    List.map2 Tuple.pair
        [ 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258 ]
        [ 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0 ]
        |> List.indexedMap (\i ( base, extra ) -> ( i, ( base, extra ) ))
        |> List.reverse
        |> List.map (\( i, ( base, extra ) ) -> ( i * 65536 + base, extra ))


distanceBases : List ( Int, Int )
distanceBases =
    [ 1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577 ]
        |> List.indexedMap
            (\i base ->
                ( i * 65536 + base
                , if i < 4 then
                    0

                  else
                    i // 2 - 1
                )
            )
        |> List.reverse


{-| The code (index), base and extra bits of the last of the bases at or below `n`.
-}
findBase : Int -> List ( Int, Int ) -> ( Int, Int, Int )
findBase n bases =
    case bases of
        ( packed, extra ) :: rest ->
            if modBy 65536 packed <= n then
                ( packed // 65536, modBy 65536 packed, extra )

            else
                findBase n rest

        [] ->
            ( 0, 0, 0 )


{-| A copy of `length` bytes (3 to 258) from `distance` bytes back (1 to 32768).
-}
writeMatch : Int -> Int -> Writer -> Writer
writeMatch length distance writer =
    let
        ( lengthCode, lengthBase, lengthExtra ) =
            findBase length lengthBases

        ( distanceCode, distanceBase, distanceExtra ) =
            findBase distance distanceBases
    in
    writer
        |> writeSymbol (257 + lengthCode)
        |> writeBits lengthExtra (length - lengthBase)
        |> writeCode 5 distanceCode
        |> writeBits distanceExtra (distance - distanceBase)


writePixel : Int -> Writer -> Writer
writePixel pixel writer =
    writer
        |> writeSymbol (pixel // 16777216)
        |> writeSymbol (modBy 256 (pixel // 65536))
        |> writeSymbol (modBy 256 (pixel // 256))
        |> writeSymbol (modBy 256 pixel)


{-| A run of `count` pixels that are a copy of the ones `distance` bytes back, in copies of
at most 258 bytes (deflate's longest) and at least 3.
-}
writeRun : Int -> Int -> Writer -> Writer
writeRun count distance writer =
    writeCopies (4 * count) distance writer


writeCopies : Int -> Int -> Writer -> Writer
writeCopies bytes distance writer =
    if bytes <= 258 then
        writeMatch bytes distance writer

    else
        let
            piece : Int
            piece =
                if bytes - 258 >= 3 then
                    258

                else
                    255
        in
        writeCopies (bytes - piece) distance (writeMatch piece distance writer)


type alias Adler =
    { a : Int, b : Int }


adlerByte : Int -> Adler -> Adler
adlerByte byte adler =
    let
        a : Int
        a =
            modBy 65521 (adler.a + byte)
    in
    { a = a, b = modBy 65521 (adler.b + a) }


adlerPixel : Int -> Adler -> Adler
adlerPixel pixel adler =
    adler
        |> adlerByte (pixel // 16777216)
        |> adlerByte (modBy 256 (pixel // 65536))
        |> adlerByte (modBy 256 (pixel // 256))
        |> adlerByte (modBy 256 pixel)


{-| The zlib stream of the rows (each a filter byte, 0, then its pixels' bytes): one
deflate block with the fixed codes, and the Adler-32 of the rows.
-}
zlib : Pixels -> Bytes
zlib picture =
    let
        width : Int
        width =
            picture.width

        at : Int -> Int
        at i =
            Array.get i picture.pixels |> Maybe.withDefault 0

        -- How many pixels from `i` on (to the row's end) are the same as `back` pixels before.
        runFrom : Int -> Int -> Int -> Int -> Int
        runFrom back rowEnd i count =
            if i < rowEnd && at i == at (i - back) then
                runFrom back rowEnd (i + 1) (count + 1)

            else
                count

        -- The bytes a row up, counting its filter byte. Too far for deflate on rows of over 8191 pixels.
        upDistance : Int
        upDistance =
            4 * width + 1

        row : Int -> Writer -> Writer
        row y writer =
            let
                start : Int
                start =
                    y * width

                rowEnd : Int
                rowEnd =
                    start + width

                go : Int -> Writer -> Writer
                go i w =
                    if i >= rowEnd then
                        w

                    else
                        let
                            left : Int
                            left =
                                if i > start then
                                    runFrom 1 rowEnd i 0

                                else
                                    0

                            up : Int
                            up =
                                if y > 0 && upDistance <= 32768 then
                                    runFrom width rowEnd i 0

                                else
                                    0
                        in
                        if left == 0 && up == 0 then
                            go (i + 1) (writePixel (at i) w)

                        else if left == 0 && i + 1 < rowEnd && runFrom 1 rowEnd (i + 1) 0 + 1 >= up then
                            -- The pixels from the next on are as well a copy of the one to their
                            -- left, which is cheaper to say than a copy of the row above.
                            go (i + 1) (writeRun 1 upDistance w)

                        else if left >= up then
                            go (i + left) (writeRun left 4 w)

                        else
                            go (i + up) (writeRun up upDistance w)
            in
            go start (writeSymbol 0 writer)

        rows : Int -> Writer -> Writer
        rows y writer =
            if y >= picture.height then
                writer

            else
                rows (y + 1) (row y writer)

        compressed : Writer
        compressed =
            { pending = 0, count = 0, out = [] }
                |> writeBits 1 1
                |> writeBits 2 1
                |> rows 0
                |> writeSymbol 256
                |> toByte

        adler : Adler
        adler =
            Array.foldl
                (\pixel ( i, sum ) ->
                    ( i + 1
                    , if modBy width i == 0 then
                        adlerPixel pixel (adlerByte 0 sum)

                      else
                        adlerPixel pixel sum
                    )
                )
                ( 0, { a = 1, b = 0 } )
                picture.pixels
                |> Tuple.second
    in
    BE.encode
        (BE.sequence
            [ BE.unsignedInt8 0x78
            , BE.unsignedInt8 0x01
            , BE.sequence (List.map BE.unsignedInt8 (List.reverse compressed.out))
            , BE.unsignedInt16 BE adler.b
            , BE.unsignedInt16 BE adler.a
            ]
        )
