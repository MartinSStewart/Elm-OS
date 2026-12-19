module WebP exposing (Image, cacheIndex, decode, pixel, planeDistance, toPixels)

{-| Lossless WebP (VP8L) pictures: what the sprites in elm/assets/Sprites and the pixel font
in elm/assets/Fonts are saved as. Lossy WebP (VP8) isn't read.

After the WebP Lossless Bitstream Specification (RFC 9649). Speed isn't the point: the
pictures this reads are small, and it reads them once as a program starts.

-}

import Array
import Bitwise
import ByteWords
import Bytes
import FlatArray


{-| A picture: `width` x `height` pixels, row by row, each 0xAARRGGBB.
-}
type alias Image =
    { width : Int
    , height : Int
    , argb : Array.Array Int
    }


{-| The pixel at x, y as red, green, blue and alpha, 0 to 255 each (transparent black
outside the picture).
-}
pixel : Int -> Int -> Image -> { red : Int, green : Int, blue : Int, alpha : Int }
pixel x y image =
    let
        p =
            if x < 0 || y < 0 || x >= image.width || y >= image.height then
                0

            else
                Array.get (y * image.width + x) image.argb |> Maybe.withDefault 0
    in
    { red = channel 16 p, green = channel 8 p, blue = channel 0 p, alpha = channel 24 p }


{-| The picture's pixels as Image.Pixels has them: each 0xRRGGBBAA.
-}
toPixels : Image -> { width : Int, height : Int, pixels : Array.Array Int }
toPixels image =
    { width = image.width
    , height = image.height
    , pixels = Array.map (\p -> modBy 16777216 p * 256 + p // 16777216) image.argb
    }


{-| A WebP file's picture, if it is a lossless one this can read.
-}
decode : Bytes.Bytes -> Maybe Image
decode bytes =
    let
        words =
            ByteWords.fromBytes bytes

        size =
            Bytes.width bytes
    in
    if fourCc words 0 == "RIFF" && fourCc words 8 == "WEBP" then
        findVp8l words size 12

    else
        Nothing


{-| The four characters at this byte.
-}
fourCc : FlatArray.FlatArray Int -> Int -> String
fourCc words at =
    List.range at (at + 3)
        |> List.map (\i -> Char.fromCode (ByteWords.byteAt i words))
        |> String.fromList


u32At : FlatArray.FlatArray Int -> Int -> Int
u32At words at =
    List.foldr (\i acc -> acc * 256 + ByteWords.byteAt (at + i) words) 0 [ 0, 1, 2, 3 ]


{-| Walks the RIFF chunks from this byte to the VP8L one (an extended file, VP8X, has
others first).
-}
findVp8l : FlatArray.FlatArray Int -> Int -> Int -> Maybe Image
findVp8l words size at =
    if at + 8 > size then
        Nothing

    else
        let
            chunkSize =
                u32At words (at + 4)
        in
        if fourCc words at == "VP8L" then
            vp8l words (8 * (at + 8))

        else
            findVp8l words size (at + 8 + chunkSize + modBy 2 chunkSize)



-- READING BITS


{-| `n` bits (at most 24) from bit `pos` on, the first the lowest: bits are taken from
each byte lowest first.
-}
bitsAt : FlatArray.FlatArray Int -> Int -> Int -> Int
bitsAt words pos n =
    let
        k =
            Bitwise.shiftRightBy 5 pos

        off =
            Bitwise.and pos 31

        low =
            Bitwise.shiftRightZfBy off (wordAt k words)

        value =
            if off + n > 32 then
                Bitwise.or low (Bitwise.shiftLeftBy (32 - off) (wordAt (k + 1) words))

            else
                low
    in
    Bitwise.and value (Bitwise.shiftLeftBy n 1 - 1)


wordAt : Int -> FlatArray.FlatArray Int -> Int
wordAt k words =
    FlatArray.get k words |> Maybe.withDefault 0


{-| Where reading has got to, and the words read from.
-}
type alias Reader =
    { words : FlatArray.FlatArray Int, pos : Int }


read : Int -> Reader -> ( Int, Reader )
read n r =
    ( bitsAt r.words r.pos n, { r | pos = r.pos + n } )



-- THE BITSTREAM


vp8l : FlatArray.FlatArray Int -> Int -> Maybe Image
vp8l words pos =
    let
        r0 =
            { words = words, pos = pos }

        ( signature, r1 ) =
            read 8 r0

        ( widthMinus1, r2 ) =
            read 14 r1

        ( heightMinus1, r3 ) =
            read 14 r2

        ( _, r4 ) =
            read 1 r3

        ( version, r5 ) =
            read 3 r4

        width =
            widthMinus1 + 1

        height =
            heightMinus1 + 1
    in
    if signature /= 0x2F || version /= 0 then
        Nothing

    else
        readTransforms width height [] r5
            |> Maybe.andThen
                (\( transforms, xSize, r6 ) ->
                    imageStream True xSize height r6
                        |> Maybe.map
                            (\( coded, _ ) ->
                                { width = width
                                , height = height
                                , argb = List.foldl (\t acc -> undo width height t acc) coded transforms
                                }
                            )
                )


{-| A transform the picture was coded with: the predictor and colour transforms with
their size bits, image of blocks and its width; colour indexing with its colour table
and width bits.
-}
type Transform
    = Predictor Int (Array.Array Int) Int
    | ColorTransform Int (Array.Array Int) Int
    | SubtractGreen
    | ColorIndexing (Array.Array Int) Int


{-| The transforms, last read first (the order they are undone in), and the width the
picture's pixels are coded at (colour indexing packs several into one).
-}
readTransforms : Int -> Int -> List Transform -> Reader -> Maybe ( List Transform, Int, Reader )
readTransforms xSize height done r =
    let
        ( more, r1 ) =
            read 1 r
    in
    if more == 0 then
        Just ( done, xSize, r1 )

    else if List.length done >= 4 then
        Nothing

    else
        let
            ( kind, r2 ) =
                read 2 r1
        in
        case kind of
            0 ->
                blockImage xSize height r2 |> Maybe.andThen (\( b, r3 ) -> readTransforms xSize height (Predictor b.bits b.image b.width :: done) r3)

            1 ->
                blockImage xSize height r2 |> Maybe.andThen (\( b, r3 ) -> readTransforms xSize height (ColorTransform b.bits b.image b.width :: done) r3)

            2 ->
                readTransforms xSize height (SubtractGreen :: done) r2

            _ ->
                let
                    ( sizeMinus1, r3 ) =
                        read 8 r2

                    tableSize =
                        sizeMinus1 + 1

                    widthBits =
                        if tableSize <= 2 then
                            3

                        else if tableSize <= 4 then
                            2

                        else if tableSize <= 16 then
                            1

                        else
                            0
                in
                imageStream False tableSize 1 r3
                    |> Maybe.andThen
                        (\( table, r4 ) ->
                            readTransforms
                                (divRoundUp xSize widthBits)
                                height
                                (ColorIndexing (undoDeltas table) widthBits :: done)
                                r4
                        )


divRoundUp : Int -> Int -> Int
divRoundUp n bits =
    Bitwise.shiftRightBy bits (n + Bitwise.shiftLeftBy bits 1 - 1)


{-| A predictor or colour transform's image of blocks: its size bits, pixels and width.
-}
blockImage : Int -> Int -> Reader -> Maybe ( { bits : Int, image : Array.Array Int, width : Int }, Reader )
blockImage xSize height r =
    let
        ( bitsMinus2, r1 ) =
            read 3 r

        bits =
            bitsMinus2 + 2

        w =
            divRoundUp xSize bits
    in
    imageStream False w (divRoundUp height bits) r1
        |> Maybe.map (\( image, r2 ) -> ( { bits = bits, image = image, width = w }, r2 ))


{-| The colour table: each entry is the one before plus itself, channel by channel.
-}
undoDeltas : Array.Array Int -> Array.Array Int
undoDeltas table =
    Array.foldl
        (\p ( prev, acc ) ->
            let
                q =
                    addPixels prev p
            in
            ( q, Array.push q acc )
        )
        ( 0, Array.empty )
        table
        |> Tuple.second



-- ENTROPY-CODED IMAGES


{-| A group of prefix codes: green (with lengths and colour cache indexes), red, blue,
alpha and distance.
-}
type alias Group =
    { green : Code, red : Code, blue : Code, alpha : Code, distance : Code }


{-| An entropy-coded image: `main` for the picture itself (which may have several groups
of codes), otherwise one of the transforms' images.
-}
imageStream : Bool -> Int -> Int -> Reader -> Maybe ( Array.Array Int, Reader )
imageStream main xSize ySize r =
    let
        ( hasCache, r1 ) =
            read 1 r

        ( cacheBits, r2 ) =
            if hasCache == 1 then
                read 4 r1

            else
                ( 0, r1 )
    in
    if hasCache == 1 && (cacheBits < 1 || cacheBits > 11) then
        Nothing

    else
        let
            ( hasMeta, r3 ) =
                if main then
                    read 1 r2

                else
                    ( 0, r2 )

            meta =
                if hasMeta == 1 then
                    let
                        ( prefixBitsMinus2, r4 ) =
                            read 3 r3

                        prefixBits =
                            prefixBitsMinus2 + 2

                        w =
                            divRoundUp xSize prefixBits
                    in
                    imageStream False w (divRoundUp ySize prefixBits) r4
                        |> Maybe.map
                            (\( image, r5 ) ->
                                let
                                    groupOf =
                                        Array.map (\p -> Bitwise.and 0xFFFF (Bitwise.shiftRightZfBy 8 p)) image
                                in
                                ( Just { bits = prefixBits, width = w, groups = groupOf }
                                , 1 + Array.foldl max 0 groupOf
                                , r5
                                )
                            )

                else
                    Just ( Nothing, 1, r3 )

            cacheSize =
                if hasCache == 1 then
                    Bitwise.shiftLeftBy cacheBits 1

                else
                    0
        in
        meta
            |> Maybe.andThen
                (\( entropy, groupCount, r4 ) ->
                    readGroups (256 + 24 + cacheSize) groupCount [] r4
                        |> Maybe.andThen
                            (\( groups, r5 ) ->
                                let
                                    ctx =
                                        { xSize = xSize
                                        , total = xSize * ySize
                                        , groups = groups
                                        , entropy = entropy
                                        , cacheBits = cacheBits
                                        }
                                in
                                decodePixels ctx 0 (Array.repeat cacheSize 0) Array.empty r5
                            )
                )


readGroups : Int -> Int -> List Group -> Reader -> Maybe ( Array.Array Group, Reader )
readGroups greenSize count done r =
    if count == 0 then
        Just ( Array.fromList (List.reverse done), r )

    else
        readCode greenSize r
            |> Maybe.andThen
                (\( green, r1 ) ->
                    readCode 256 r1
                        |> Maybe.andThen
                            (\( red, r2 ) ->
                                readCode 256 r2
                                    |> Maybe.andThen
                                        (\( blue, r3 ) ->
                                            readCode 256 r3
                                                |> Maybe.andThen
                                                    (\( alpha, r4 ) ->
                                                        readCode 40 r4
                                                            |> Maybe.andThen
                                                                (\( distance, r5 ) ->
                                                                    readGroups greenSize
                                                                        (count - 1)
                                                                        ({ green = green, red = red, blue = blue, alpha = alpha, distance = distance } :: done)
                                                                        r5
                                                                )
                                                    )
                                        )
                            )
                )


type alias Context =
    { xSize : Int
    , total : Int
    , groups : Array.Array Group
    , entropy : Maybe { bits : Int, width : Int, groups : Array.Array Int }
    , cacheBits : Int
    }


decodePixels : Context -> Int -> Array.Array Int -> Array.Array Int -> Reader -> Maybe ( Array.Array Int, Reader )
decodePixels ctx at cache out r =
    if at >= ctx.total then
        Just ( out, r )

    else
        let
            groupIndex =
                case ctx.entropy of
                    Just e ->
                        let
                            x =
                                modBy ctx.xSize at

                            y =
                                at // ctx.xSize
                        in
                        Array.get (Bitwise.shiftRightBy e.bits y * e.width + Bitwise.shiftRightBy e.bits x) e.groups
                            |> Maybe.withDefault 0

                    Nothing ->
                        0
        in
        case Array.get groupIndex ctx.groups of
            Nothing ->
                Nothing

            Just group ->
                let
                    ( s, r1 ) =
                        readSymbol group.green r
                in
                if s < 0 then
                    Nothing

                else if s < 256 then
                    let
                        ( red, r2 ) =
                            readSymbol group.red r1

                        ( blue, r3 ) =
                            readSymbol group.blue r2

                        ( alpha, r4 ) =
                            readSymbol group.alpha r3
                    in
                    if red < 0 || blue < 0 || alpha < 0 then
                        Nothing

                    else
                        let
                            p =
                                argb alpha red s blue
                        in
                        decodePixels ctx (at + 1) (cached ctx p cache) (Array.push p out) r4

                else if s < 256 + 24 then
                    let
                        ( length, r2 ) =
                            lz77Value (s - 256) r1

                        ( distanceSymbol, r3 ) =
                            readSymbol group.distance r2
                    in
                    if distanceSymbol < 0 then
                        Nothing

                    else
                        let
                            ( distanceCode, r4 ) =
                                lz77Value distanceSymbol r3

                            distance =
                                planeDistance ctx.xSize distanceCode
                        in
                        if distance > at || at + length > ctx.total then
                            Nothing

                        else
                            let
                                ( out2, cache2 ) =
                                    copy ctx (at - distance) length out cache
                            in
                            decodePixels ctx (at + length) cache2 out2 r4

                else
                    case Array.get (s - 280) cache of
                        Just p ->
                            decodePixels ctx (at + 1) (cached ctx p cache) (Array.push p out) r1

                        Nothing ->
                            Nothing


copy : Context -> Int -> Int -> Array.Array Int -> Array.Array Int -> ( Array.Array Int, Array.Array Int )
copy ctx from length out cache =
    if length <= 0 then
        ( out, cache )

    else
        let
            p =
                Array.get from out |> Maybe.withDefault 0
        in
        copy ctx (from + 1) (length - 1) (Array.push p out) (cached ctx p cache)


{-| The colour cache with this pixel in it.
-}
cached : Context -> Int -> Array.Array Int -> Array.Array Int
cached ctx p cache =
    if ctx.cacheBits == 0 then
        cache

    else
        Array.set (cacheIndex ctx.cacheBits p) p cache


{-| (0x1E35A7BD \* p) mod 2^32, its top `bits` bits; in pieces small enough to be exact
in JavaScript too.
-}
cacheIndex : Int -> Int -> Int
cacheIndex bits p =
    let
        k =
            0x1E35A7BD

        low =
            Bitwise.and p 0xFFFF

        high =
            Bitwise.shiftRightZfBy 16 p

        product =
            modBy 4294967296 (k * low + 65536 * modBy 65536 (k * high))
    in
    product // (2 ^ (32 - bits))


{-| A length or distance from its prefix symbol and the extra bits after it.
-}
lz77Value : Int -> Reader -> ( Int, Reader )
lz77Value prefix r =
    if prefix < 4 then
        ( prefix + 1, r )

    else
        let
            extraBits =
                Bitwise.shiftRightBy 1 (prefix - 2)

            offset =
                Bitwise.shiftLeftBy extraBits (2 + Bitwise.and prefix 1)

            ( extra, r1 ) =
                read extraBits r
        in
        ( offset + extra + 1, r1 )


{-| A distance code as a distance back in pixels: the first 120 are nearby pixels in
the plane, by their x and y offsets.
-}
planeDistance : Int -> Int -> Int
planeDistance xSize code =
    if code > 120 then
        code - 120

    else
        case Array.get (code - 1) distanceMap of
            Just ( dx, dy ) ->
                max 1 (dx + dy * xSize)

            Nothing ->
                1


distanceMap : Array.Array ( Int, Int )
distanceMap =
    Array.fromList
        [ ( 0, 1 )
        , ( 1, 0 )
        , ( 1, 1 )
        , ( -1, 1 )
        , ( 0, 2 )
        , ( 2, 0 )
        , ( 1, 2 )
        , ( -1, 2 )
        , ( 2, 1 )
        , ( -2, 1 )
        , ( 2, 2 )
        , ( -2, 2 )
        , ( 0, 3 )
        , ( 3, 0 )
        , ( 1, 3 )
        , ( -1, 3 )
        , ( 3, 1 )
        , ( -3, 1 )
        , ( 2, 3 )
        , ( -2, 3 )
        , ( 3, 2 )
        , ( -3, 2 )
        , ( 0, 4 )
        , ( 4, 0 )
        , ( 1, 4 )
        , ( -1, 4 )
        , ( 4, 1 )
        , ( -4, 1 )
        , ( 3, 3 )
        , ( -3, 3 )
        , ( 2, 4 )
        , ( -2, 4 )
        , ( 4, 2 )
        , ( -4, 2 )
        , ( 0, 5 )
        , ( 3, 4 )
        , ( -3, 4 )
        , ( 4, 3 )
        , ( -4, 3 )
        , ( 5, 0 )
        , ( 1, 5 )
        , ( -1, 5 )
        , ( 5, 1 )
        , ( -5, 1 )
        , ( 2, 5 )
        , ( -2, 5 )
        , ( 5, 2 )
        , ( -5, 2 )
        , ( 4, 4 )
        , ( -4, 4 )
        , ( 3, 5 )
        , ( -3, 5 )
        , ( 5, 3 )
        , ( -5, 3 )
        , ( 0, 6 )
        , ( 6, 0 )
        , ( 1, 6 )
        , ( -1, 6 )
        , ( 6, 1 )
        , ( -6, 1 )
        , ( 2, 6 )
        , ( -2, 6 )
        , ( 6, 2 )
        , ( -6, 2 )
        , ( 4, 5 )
        , ( -4, 5 )
        , ( 5, 4 )
        , ( -5, 4 )
        , ( 3, 6 )
        , ( -3, 6 )
        , ( 6, 3 )
        , ( -6, 3 )
        , ( 0, 7 )
        , ( 7, 0 )
        , ( 1, 7 )
        , ( -1, 7 )
        , ( 5, 5 )
        , ( -5, 5 )
        , ( 7, 1 )
        , ( -7, 1 )
        , ( 4, 6 )
        , ( -4, 6 )
        , ( 6, 4 )
        , ( -6, 4 )
        , ( 2, 7 )
        , ( -2, 7 )
        , ( 7, 2 )
        , ( -7, 2 )
        , ( 3, 7 )
        , ( -3, 7 )
        , ( 7, 3 )
        , ( -7, 3 )
        , ( 5, 6 )
        , ( -5, 6 )
        , ( 6, 5 )
        , ( -6, 5 )
        , ( 8, 0 )
        , ( 4, 7 )
        , ( -4, 7 )
        , ( 7, 4 )
        , ( -7, 4 )
        , ( 8, 1 )
        , ( 8, 2 )
        , ( 6, 6 )
        , ( -6, 6 )
        , ( 8, 3 )
        , ( 5, 7 )
        , ( -5, 7 )
        , ( 7, 5 )
        , ( -7, 5 )
        , ( 8, 4 )
        , ( 6, 7 )
        , ( -6, 7 )
        , ( 7, 6 )
        , ( -7, 6 )
        , ( 8, 5 )
        , ( 7, 7 )
        , ( -7, 7 )
        , ( 8, 6 )
        , ( 8, 7 )
        ]



-- PREFIX CODES


{-| A canonical prefix code: how many codes of each length (1 to 15) and the symbols in
order of their codes; or the one symbol of a code that takes no bits.
-}
type Code
    = Only Int
    | Canonical (FlatArray.FlatArray Int) (FlatArray.FlatArray Int)


{-| A code from each symbol's code length (0 for one not used).
-}
fromLengths : List Int -> Maybe Code
fromLengths lengths =
    let
        used =
            List.indexedMap (\symbol length -> ( length, symbol )) lengths
                |> List.filter (\( length, _ ) -> length > 0)
                |> List.sort
    in
    case used of
        [] ->
            Nothing

        [ ( _, symbol ) ] ->
            Just (Only symbol)

        _ ->
            Just
                (Canonical
                    (FlatArray.initialize 16 (\len -> List.length (List.filter (\( l, _ ) -> l == len) used)))
                    (FlatArray.fromList (List.map Tuple.second used))
                )


{-| The next symbol, -1 if the bits there aren't one.
-}
readSymbol : Code -> Reader -> ( Int, Reader )
readSymbol code r =
    case code of
        Only symbol ->
            ( symbol, r )

        Canonical counts symbols ->
            canonical counts symbols r 1 0 0 0


canonical : FlatArray.FlatArray Int -> FlatArray.FlatArray Int -> Reader -> Int -> Int -> Int -> Int -> ( Int, Reader )
canonical counts symbols r length code0 first index =
    if length > 15 then
        ( -1, r )

    else
        let
            code =
                code0 + bitsAt r.words (r.pos + length - 1) 1

            count =
                FlatArray.get length counts |> Maybe.withDefault 0
        in
        if code - count < first then
            ( FlatArray.get (index + code - first) symbols |> Maybe.withDefault -1
            , { r | pos = r.pos + length }
            )

        else
            canonical counts symbols r (length + 1) (code * 2) ((first + count) * 2) (index + count)


codeLengthOrder : List Int
codeLengthOrder =
    [ 17, 18, 0, 1, 2, 3, 4, 5, 16, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15 ]


readCode : Int -> Reader -> Maybe ( Code, Reader )
readCode alphabetSize r =
    let
        ( simple, r1 ) =
            read 1 r
    in
    if simple == 1 then
        let
            ( twoSymbols, r2 ) =
                read 1 r1

            ( firstIs8Bits, r3 ) =
                read 1 r2

            ( firstSymbol, r4 ) =
                read (1 + 7 * firstIs8Bits) r3
        in
        if twoSymbols == 1 then
            let
                ( secondSymbol, r5 ) =
                    read 8 r4
            in
            if firstSymbol == secondSymbol then
                Just ( Only firstSymbol, r5 )

            else
                Just
                    ( Canonical
                        (FlatArray.initialize 16
                            (\l ->
                                if l == 1 then
                                    2

                                else
                                    0
                            )
                        )
                        (FlatArray.fromList (List.sort [ firstSymbol, secondSymbol ]))
                    , r5
                    )

        else
            Just ( Only firstSymbol, r4 )

    else
        let
            ( countMinus4, r2 ) =
                read 4 r1

            ( codeLengthLengths, r3 ) =
                List.foldl
                    (\i ( acc, rr ) ->
                        if i < countMinus4 + 4 then
                            let
                                ( l, rr2 ) =
                                    read 3 rr
                            in
                            ( l :: acc, rr2 )

                        else
                            ( 0 :: acc, rr )
                    )
                    ( [], r2 )
                    (List.range 0 18)
                    |> Tuple.mapFirst List.reverse

            byOrder =
                List.map2 Tuple.pair codeLengthOrder codeLengthLengths
                    |> List.sort
                    |> List.map Tuple.second

            ( useMax, r4 ) =
                read 1 r3

            ( maxSymbol, r5 ) =
                if useMax == 1 then
                    let
                        ( n, ra ) =
                            read 3 r4

                        ( m, rb ) =
                            read (2 + 2 * n) ra
                    in
                    ( 2 + m, rb )

                else
                    ( alphabetSize, r4 )
        in
        if maxSymbol > alphabetSize then
            Nothing

        else
            fromLengths byOrder
                |> Maybe.andThen
                    (\lengthCode ->
                        readLengths lengthCode alphabetSize maxSymbol 8 0 [] r5
                            |> Maybe.andThen (\( lengths, r6 ) -> fromLengths lengths |> Maybe.map (\c -> ( c, r6 )))
                    )


{-| The code lengths of an alphabet, read with the code length code: `left` more codes
at the most, `prev` the last length that wasn't 0.
-}
readLengths : Code -> Int -> Int -> Int -> Int -> List Int -> Reader -> Maybe ( List Int, Reader )
readLengths lengthCode alphabetSize left prev count done r =
    if count >= alphabetSize || left <= 0 then
        Just ( List.reverse done ++ List.repeat (alphabetSize - count) 0, r )

    else
        let
            ( len, r1 ) =
                readSymbol lengthCode r
        in
        if len < 0 then
            Nothing

        else if len < 16 then
            readLengths lengthCode
                alphabetSize
                (left - 1)
                (if len /= 0 then
                    len

                 else
                    prev
                )
                (count + 1)
                (len :: done)
                r1

        else
            let
                ( repeat, value, r2 ) =
                    case len of
                        16 ->
                            read 2 r1 |> (\( n, rr ) -> ( 3 + n, prev, rr ))

                        17 ->
                            read 3 r1 |> (\( n, rr ) -> ( 3 + n, 0, rr ))

                        _ ->
                            read 7 r1 |> (\( n, rr ) -> ( 11 + n, 0, rr ))
            in
            if count + repeat > alphabetSize then
                Nothing

            else
                readLengths lengthCode alphabetSize (left - 1) prev (count + repeat) (List.repeat repeat value ++ done) r2



-- PIXELS AND TRANSFORMS


channel : Int -> Int -> Int
channel shift p =
    Bitwise.and 255 (Bitwise.shiftRightZfBy shift p)


argb : Int -> Int -> Int -> Int -> Int
argb a r g b =
    a * 16777216 + r * 65536 + g * 256 + b


{-| Channel by channel, modulo 256.
-}
addPixels : Int -> Int -> Int
addPixels p q =
    argb
        (Bitwise.and 255 (channel 24 p + channel 24 q))
        (Bitwise.and 255 (channel 16 p + channel 16 q))
        (Bitwise.and 255 (channel 8 p + channel 8 q))
        (Bitwise.and 255 (channel 0 p + channel 0 q))


mapChannels2 : (Int -> Int -> Int) -> Int -> Int -> Int
mapChannels2 f p q =
    argb (f (channel 24 p) (channel 24 q)) (f (channel 16 p) (channel 16 q)) (f (channel 8 p) (channel 8 q)) (f (channel 0 p) (channel 0 q))


average2 : Int -> Int -> Int
average2 =
    mapChannels2 (\a b -> (a + b) // 2)


clamp255 : Int -> Int
clamp255 =
    clamp 0 255


undo : Int -> Int -> Transform -> Array.Array Int -> Array.Array Int
undo width height transform image =
    case transform of
        SubtractGreen ->
            Array.map
                (\p ->
                    let
                        g =
                            channel 8 p
                    in
                    argb (channel 24 p) (Bitwise.and 255 (channel 16 p + g)) g (Bitwise.and 255 (channel 0 p + g))
                )
                image

        ColorTransform bits blocks blocksWidth ->
            Array.indexedMap
                (\i p ->
                    let
                        e =
                            Array.get (Bitwise.shiftRightBy bits (i // width) * blocksWidth + Bitwise.shiftRightBy bits (modBy width i)) blocks
                                |> Maybe.withDefault 0

                        greenToRed =
                            channel 0 e

                        greenToBlue =
                            channel 8 e

                        redToBlue =
                            channel 16 e

                        g =
                            channel 8 p

                        red =
                            Bitwise.and 255 (channel 16 p + delta greenToRed g)

                        blue =
                            Bitwise.and 255 (channel 0 p + delta greenToBlue g + delta redToBlue red)
                    in
                    argb (channel 24 p) red g blue
                )
                image

        ColorIndexing table widthBits ->
            let
                packedWidth =
                    divRoundUp width widthBits

                bitsPerPixel =
                    Bitwise.shiftRightBy widthBits 8

                mask =
                    Bitwise.shiftLeftBy bitsPerPixel 1 - 1
            in
            Array.initialize (width * height)
                (\i ->
                    let
                        x =
                            modBy width i

                        packed =
                            Array.get ((i // width) * packedWidth + Bitwise.shiftRightBy widthBits x) image
                                |> Maybe.withDefault 0

                        index =
                            Bitwise.and mask (Bitwise.shiftRightBy (bitsPerPixel * Bitwise.and x (Bitwise.shiftLeftBy widthBits 1 - 1)) (channel 8 packed))
                    in
                    Array.get index table |> Maybe.withDefault 0
                )

        Predictor bits modes modesWidth ->
            List.foldl
                (\i out ->
                    let
                        x =
                            modBy width i

                        y =
                            i // width

                        at j =
                            Array.get j out |> Maybe.withDefault 0

                        residual =
                            Array.get i image |> Maybe.withDefault 0

                        prediction =
                            if i == 0 then
                                0xFF000000

                            else if y == 0 then
                                at (i - 1)

                            else if x == 0 then
                                at (i - width)

                            else
                                let
                                    mode =
                                        Array.get (Bitwise.shiftRightBy bits y * modesWidth + Bitwise.shiftRightBy bits x) modes
                                            |> Maybe.withDefault 0
                                            |> channel 8
                                in
                                predict mode (at (i - 1)) (at (i - width)) (at (i - width + 1)) (at (i - width - 1))
                    in
                    Array.push (addPixels residual prediction) out
                )
                Array.empty
                (List.range 0 (width * height - 1))


{-| (int8 t \* int8 c) >> 5, as the colour transform adds it.
-}
delta : Int -> Int -> Int
delta t c =
    let
        signed v =
            if v >= 128 then
                v - 256

            else
                v
    in
    Bitwise.shiftRightBy 5 (signed t * signed c)


predict : Int -> Int -> Int -> Int -> Int -> Int
predict mode left top topRight topLeft =
    case Bitwise.and mode 15 of
        0 ->
            0xFF000000

        1 ->
            left

        2 ->
            top

        3 ->
            topRight

        4 ->
            topLeft

        5 ->
            average2 (average2 left topRight) top

        6 ->
            average2 left topLeft

        7 ->
            average2 left top

        8 ->
            average2 topLeft top

        9 ->
            average2 top topRight

        10 ->
            average2 (average2 left topLeft) (average2 top topRight)

        11 ->
            select left top topLeft

        12 ->
            clampAddSubtractFull left top topLeft

        13 ->
            clampAddSubtractHalf (average2 left top) topLeft

        _ ->
            0xFF000000


select : Int -> Int -> Int -> Int
select left top topLeft =
    let
        distance p q =
            List.sum (List.map (\s -> abs (channel s p - channel s q)) [ 24, 16, 8, 0 ])

        -- How far the prediction left + top - topLeft is from each.
        toLeft =
            distance top topLeft

        toTop =
            distance left topLeft
    in
    if toLeft < toTop then
        left

    else
        top


clampAddSubtractFull : Int -> Int -> Int -> Int
clampAddSubtractFull a b c =
    argb
        (clamp255 (channel 24 a + channel 24 b - channel 24 c))
        (clamp255 (channel 16 a + channel 16 b - channel 16 c))
        (clamp255 (channel 8 a + channel 8 b - channel 8 c))
        (clamp255 (channel 0 a + channel 0 b - channel 0 c))


clampAddSubtractHalf : Int -> Int -> Int
clampAddSubtractHalf a b =
    mapChannels2 (\x y -> clamp255 (x + (x - y) // 2)) a b
