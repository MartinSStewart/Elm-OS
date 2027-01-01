module Vorbis exposing
    ( Info, Point, info, samplesPerBlock, tags
    , Decoder, startAt, next
    )

{-| Decodes Vorbis (the Vorbis I specification, <https://xiph.org/vorbis/doc/Vorbis_I_spec.html>), the
sound of most `.ogg` files, as it is played.

As in Mp3.elm, the file is read through a function that gives a part of it, and never has to be in memory
whole: `info` goes through its packets once, looking only at how long each one's sound is, and a `Decoder`
reads each packet when it gets to it.

A packet gives between 32 and 4096 samples, so what comes out is cut into blocks of `samplesPerBlock`. Each
overlaps the one before it, which is why `startAt` decodes one packet more than it gives the sound of.

The packets are made of what the file itself describes at its start (`Setup`): its own Huffman codes and
the numbers they stand for.

Not read: floors and residues of type 0, which only encoders from before Vorbis 1.0 made. Of files put behind
each other, the first is played.

@docs Info, Point, info, samplesPerBlock, tags
@docs Decoder, startAt, next

-}

import Array exposing (Array)
import Bits
import Bitwise
import ByteWords
import Bytes exposing (Bytes)
import Bytes.Decode
import CosineTransform
import Dict exposing (Dict)
import FlatArray exposing (FlatArray)
import Ogg
import Set exposing (Set)


{-| What `info` finds out about a file, all that is needed to play it from anywhere.
-}
type alias Info =
    { sampleRate : Int
    , -- 1, or 2 also for a file with more, which are mixed together
      channels : Int
    , -- The number of the sound's stream in the file
      stream : Int
    , -- The samples to leave out at the start, and how many there are after them
      skip : Int
    , samples : Int
    , -- Places to start reading from, about a second apart, the first at the start
      points : List Point
    }


type alias Point =
    { -- Where a page starts in the file
      page : Int
    , -- How many samples there are before the end of the first packet that starts in it
      samples : Int
    }


{-| Samples of each channel in a block, at this sample rate.
-}
samplesPerBlock : Int -> Int
samplesPerBlock sampleRate =
    if sampleRate <= 96000 then
        1024

    else
        2048


at : Int -> FlatArray Int -> Int
at i array =
    FlatArray.get i array |> Maybe.withDefault 0


number : Int -> FlatArray Float -> Float
number i array =
    FlatArray.get i array |> Maybe.withDefault 0



-- THE WHOLE FILE


{-| Goes through the packets of a file.
-}
info : Ogg.Read -> Result String Info
info read =
    let
        first : List ( Int, Bytes )
        first =
            Ogg.firstPackets read
    in
    case List.filter (\( _, packet ) -> startsWith (1 :: vorbis) packet) first of
        ( stream, _ ) :: _ ->
            readSetup read stream
                |> Result.andThen
                    (\( setup, packets ) ->
                        let
                            counted : Count
                            counted =
                                count
                                    maxPackets
                                    read
                                    setup
                                    packets
                                    { samples = 0, before = Nothing, shift = Nothing, end = 0, points = [] }

                            skip : Int
                            skip =
                                -- A file cut out of a longer one starts at a later number, and one
                                -- that says it has fewer samples has some to leave out.
                                max 0 -(Maybe.withDefault 0 counted.shift)
                        in
                        if counted.end - skip <= 0 then
                            Err "it has no sound"

                        else
                            Ok
                                { sampleRate = setup.sampleRate
                                , channels = min 2 setup.channels
                                , stream = stream
                                , skip = skip
                                , samples = counted.end - skip
                                , points = List.reverse counted.points
                                }
                    )

        [] ->
            if List.any (\( _, packet ) -> startsWith [ 0x4F, 0x70, 0x75, 0x73 ] packet) first then
                Err "its sound is Opus, which can't be played yet"

            else if List.isEmpty first then
                Err "it isn't an Ogg file"

            else
                Err "it has no Vorbis sound"


{-| "vorbis", which each of the three packets before the sound starts with after its number.
-}
vorbis : List Int
vorbis =
    [ 0x76, 0x6F, 0x72, 0x62, 0x69, 0x73 ]


startsWith : List Int -> Bytes -> Bool
startsWith expected packet =
    let
        step : List Int -> Bytes.Decode.Decoder (Bytes.Decode.Step (List Int) Bool)
        step left =
            case left of
                byte :: rest ->
                    Bytes.Decode.map
                        (\found ->
                            if found == byte then
                                Bytes.Decode.Loop rest

                            else
                                Bytes.Decode.Done False
                        )
                        Bytes.Decode.unsignedInt8

                [] ->
                    Bytes.Decode.succeed (Bytes.Decode.Done True)
    in
    Bytes.Decode.decode (Bytes.Decode.loop expected step) packet == Just True


type alias Count =
    { -- How many samples the packets so far give
      samples : Int
    , -- The size of the last one's block
      before : Maybe Int
    , -- How far ahead of that the numbers in the file are
      shift : Maybe Int
    , -- How many of the samples are part of the sound: the last page can say that it ends earlier
      end : Int
    , points : List Point
    }


{-| How many packets to look through, more than a file has.
-}
maxPackets : Int
maxPackets =
    10000000


count : Int -> Ogg.Read -> Setup -> Ogg.Packets -> Count -> Count
count stepsLeft read setup packets counted =
    if stepsLeft <= 0 then
        counted

    else
        case Ogg.next read packets of
            Just ( packet, after ) ->
                case blockSize read setup packet of
                    Just size ->
                        let
                            samples : Int
                            samples =
                                counted.samples + samplesBetween counted.before size

                            shift : Maybe Int
                            shift =
                                case ( counted.shift, packet.samples ) of
                                    ( Nothing, Just numberInFile ) ->
                                        if packet.isLastPage && numberInFile < samples then
                                            -- The only page: it ends early.
                                            Just 0

                                        else
                                            Just (numberInFile - samples)

                                    _ ->
                                        counted.shift
                        in
                        count (stepsLeft - 1)
                            read
                            setup
                            after
                            { samples = samples
                            , before = Just size
                            , shift = shift
                            , end =
                                case ( packet.samples, packet.isLastPage ) of
                                    ( Just numberInFile, True ) ->
                                        clamp 0 samples (numberInFile - Maybe.withDefault 0 shift)

                                    _ ->
                                        samples
                            , points =
                                case packet.page of
                                    Just page ->
                                        if isFarEnough setup.sampleRate samples counted.points then
                                            { page = page, samples = samples } :: counted.points

                                        else
                                            counted.points

                                    Nothing ->
                                        counted.points
                            }

                    Nothing ->
                        count (stepsLeft - 1) read setup after counted

            Nothing ->
                counted


isFarEnough : Int -> Int -> List Point -> Bool
isFarEnough sampleRate samples points =
    case points of
        last :: _ ->
            samples - last.samples >= sampleRate

        [] ->
            True


{-| How many samples are done after a block of this size, when the one before had that size: from the middle
of that one to the middle of this one. The first one gives none.
-}
samplesBetween : Maybe Int -> Int -> Int
samplesBetween before size =
    case before of
        Just sizeBefore ->
            (sizeBefore + size) // 4

        Nothing ->
            0


{-| The size of the block a packet has, from its first byte; Nothing if it isn't one of sound.
-}
blockSize : Ogg.Read -> Setup -> Ogg.Packet -> Maybe Int
blockSize read setup packet =
    case packet.ranges of
        ( from, to ) :: _ ->
            if from < to then
                Bytes.Decode.decode Bytes.Decode.unsignedInt8 (read from (from + 1))
                    |> Maybe.andThen (modeOf setup)
                    |> Maybe.map (\mode -> blockSizeOf mode setup)

            else
                Nothing

        [] ->
            Nothing


modeOf : Setup -> Int -> Maybe Mode
modeOf setup firstByte =
    if Bitwise.and 1 firstByte == 1 then
        Nothing

    else
        Array.get
            (Bitwise.and (Bitwise.shiftLeftBy setup.modeBits 1 - 1) (Bitwise.shiftRightBy 1 firstByte))
            setup.modes


blockSizeOf : Mode -> Setup -> Int
blockSizeOf mode setup =
    if mode.isLong then
        setup.long.size

    else
        setup.short.size


{-| The three packets before the sound, and the place after them.
-}
readSetup : Ogg.Read -> Int -> Result String ( Setup, Ogg.Packets )
readSetup read stream =
    case Ogg.fromPage read stream 0 |> Maybe.andThen (Ogg.next read) of
        Just ( start, afterStart ) ->
            case Ogg.next read afterStart |> Maybe.andThen (\( _, afterTags ) -> Ogg.next read afterTags) of
                Just ( books, afterBooks ) ->
                    parse parseStart (Ogg.bytes read start)
                        |> Result.andThen (\found -> parse (parseSetup found) (Ogg.bytes read books))
                        |> Result.map (\setup -> ( setup, afterBooks ))

                Nothing ->
                    Err "it stops before its sound starts"

        Nothing ->
            Err "it isn't an Ogg file"


{-| The song's title and artist, as the file says; empty when it doesn't.
-}
tags : Ogg.Read -> Info -> { title : String, artist : String }
tags read file =
    let
        all : List ( String, String )
        all =
            Ogg.fromPage read file.stream 0
                |> Maybe.andThen (Ogg.next read)
                |> Maybe.andThen (\( _, after ) -> Ogg.next read after)
                |> Maybe.andThen (\( packet, _ ) -> Bytes.Decode.decode decodeTags (Ogg.bytes read packet))
                |> Maybe.withDefault []

        named : String -> String
        named name =
            List.filter (\( key, value ) -> key == name && value /= "") all |> List.map Tuple.second |> String.join ", "
    in
    { title = named "TITLE", artist = named "ARTIST" }


{-| The names (in capitals) and values of the tags.
-}
decodeTags : Bytes.Decode.Decoder (List ( String, String ))
decodeTags =
    let
        u32 : Bytes.Decode.Decoder Int
        u32 =
            Bytes.Decode.unsignedInt32 Bytes.LE

        step :
            ( Int, List ( String, String ) )
            -> Bytes.Decode.Decoder (Bytes.Decode.Step ( Int, List ( String, String ) ) (List ( String, String )))
        step ( left, done ) =
            if left <= 0 then
                Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse done))

            else
                u32
                    |> Bytes.Decode.andThen
                        (\width ->
                            if width > longestTag then
                                Bytes.Decode.map (\_ -> Bytes.Decode.Loop ( left - 1, done )) (Bytes.Decode.bytes width)

                            else
                                Bytes.Decode.map
                                    (\text -> Bytes.Decode.Loop ( left - 1, toTag text :: done ))
                                    (Bytes.Decode.string width)
                        )
    in
    -- The packet's number and "vorbis", and then the encoder's name.
    Bytes.Decode.map2 (\_ width -> width) (Bytes.Decode.bytes 7) u32
        |> Bytes.Decode.andThen Bytes.Decode.bytes
        |> Bytes.Decode.andThen (\_ -> u32)
        |> Bytes.Decode.andThen (\tagCount -> Bytes.Decode.loop ( tagCount, [] ) step)


{-| Longer ones are pictures.
-}
longestTag : Int
longestTag =
    1000


toTag : String -> ( String, String )
toTag text =
    case String.split "=" text of
        name :: rest ->
            ( String.toUpper name, String.trim (String.join "=" rest) )

        [] ->
            ( "", "" )



-- BITS


{-| A packet's bytes for `peek`, whose first bits are the low ones: number i has the 32 bits from bit
16 i on.
-}
type alias Words =
    FlatArray Int


toWords : Bytes -> Words
toWords bytes =
    let
        words : FlatArray Int
        words =
            ByteWords.fromBytes bytes
    in
    FlatArray.initialize (2 * FlatArray.length words)
        (\i ->
            let
                word : Int
                word =
                    at (Bitwise.shiftRightBy 1 i) words
            in
            if Bitwise.and i 1 == 0 then
                word

            else
                Bitwise.shiftRightZfBy 16 word + 65536 * Bitwise.and 65535 (at (Bitwise.shiftRightBy 1 i + 1) words)
        )


{-| `n` bits (at most 16) from this bit on, the first the lowest.
-}
peek : Words -> Int -> Int -> Int
peek words pos n =
    Bitwise.and
        (Bitwise.shiftLeftBy n 1 - 1)
        (Bitwise.shiftRightZfBy (Bitwise.and pos 15) (at (Bitwise.shiftRightBy 4 pos) words))


{-| How many bits a number takes.
-}
bitsFor : Int -> Int
bitsFor n =
    if n <= 0 then
        0

    else
        1 + bitsFor (n // 2)


{-| The 8 bits of a byte the other way round, for each byte.
-}
turnedBytes : FlatArray Int
turnedBytes =
    FlatArray.initialize
        256
        (\byte -> List.foldl (\bit sum -> 2 * sum + Bitwise.and 1 (Bitwise.shiftRightBy bit byte)) 0 (List.range 0 7))


{-| 16 bits the other way round.
-}
turned : Int -> Int
turned bits =
    256 * at (Bitwise.and 255 bits) turnedBytes + at (Bitwise.shiftRightBy 8 bits) turnedBytes



-- PARSING


{-| Reads something from a bit on, and gives the bit after it.
-}
type alias Parser a =
    Words -> Int -> Result String ( a, Int )


{-| Reads all of a packet, which has to have as many bits as are read.
-}
parse : Parser a -> Bytes -> Result String a
parse parser packet =
    parser (toWords packet) 0
        |> Result.andThen
            (\( value, end ) ->
                if end > 8 * Bytes.width packet then
                    Err "it is damaged"

                else
                    Ok value
            )


succeed : a -> Parser a
succeed value _ pos =
    Ok ( value, pos )


fail : String -> Parser a
fail error _ _ =
    Err error


andThen : (a -> Parser b) -> Parser a -> Parser b
andThen toNext parser words pos =
    case parser words pos of
        Ok ( value, end ) ->
            toNext value words end

        Err error ->
            Err error


map : (a -> b) -> Parser a -> Parser b
map change parser =
    andThen (\value -> succeed (change value)) parser


{-| A number of up to 32 bits.
-}
bitsOf : Int -> Parser Int
bitsOf n words pos =
    if n <= 16 then
        Ok ( peek words pos n, pos + n )

    else
        Ok ( peek words pos 16 + 65536 * peek words (pos + 16) (n - 16), pos + n )


flag : Parser Bool
flag =
    map (\bit -> bit == 1) (bitsOf 1)


{-| Reads something for each of these.
-}
forEach : List a -> (a -> Parser b) -> Parser (List b)
forEach items toParser words pos =
    let
        go : List a -> Int -> List b -> Result String ( List b, Int )
        go left start done =
            case left of
                item :: rest ->
                    case toParser item words start of
                        Ok ( value, end ) ->
                            go rest end (value :: done)

                        Err error ->
                            Err error

                [] ->
                    Ok ( List.reverse done, start )
    in
    go items pos []


{-| Reads something this many times.
-}
times : Int -> Parser a -> Parser (List a)
times n parser =
    forEach (List.range 1 n) (\_ -> parser)


{-| A count in this many bits, one less than it is, and then that many of something.
-}
listOf : Int -> Parser a -> Parser (Array a)
listOf bits parser =
    bitsOf bits |> andThen (\n -> times (n + 1) parser) |> map Array.fromList



-- HOW THE PACKETS ARE CODED


type alias Setup =
    { sampleRate : Int
    , channels : Int
    , short : BlockKind
    , long : BlockKind
    , -- The first bit of a packet says whether it is sound, and the next `modeBits` which of these it is.
      modes : Array Mode
    , modeBits : Int
    , -- What each channel adds to the left and the right, for more than two
      shares : List ( Float, Float )
    }


type alias BlockKind =
    { size : Int
    , transform : CosineTransform.Transform
    , -- How a block fades in over its first half, when the one before isn't shorter
      fade : FlatArray Float
    }


type alias Mode =
    { isLong : Bool, mapping : Mapping }


type alias Mapping =
    { -- Which channels are coded as a loud one and its difference to the other
      pairs : List ( Int, Int )
    , -- For each channel
      floors : List Floor
    , -- With which channels each is for
      residues : List ( Residue, List Int )
    }


type alias Start =
    { channels : Int, sampleRate : Int, shortBits : Int, longBits : Int }


{-| The first packet: "vorbis", the version, and so on.
-}
parseStart : Parser Start
parseStart =
    parseName 1
        |> andThen (\() -> bitsOf 32)
        |> andThen
            (\version ->
                if version == 0 then
                    bitsOf 8

                else
                    fail "it has a version of Vorbis that can't be played"
            )
        |> andThen (\channels -> bitsOf 32 |> map (\sampleRate -> ( channels, sampleRate )))
        |> andThen
            (\( channels, sampleRate ) ->
                -- The bit rates are passed over.
                times 3 (bitsOf 32)
                    |> andThen (\_ -> bitsOf 4)
                    |> andThen
                        (\shortBits ->
                            bitsOf 4
                                |> map
                                    (\longBits ->
                                        { channels = channels
                                        , sampleRate = sampleRate
                                        , shortBits = shortBits
                                        , longBits = longBits
                                        }
                                    )
                        )
            )
        |> andThen
            (\start ->
                if start.sampleRate < 1 || start.sampleRate > 192000 then
                    fail "its sound has a sample rate that can't be played yet"

                else if start.channels < 1 || start.channels > 8 then
                    fail "its sound has channels that can't be played yet"

                else if start.shortBits < 6 || start.longBits > 13 || start.shortBits > start.longBits then
                    fail damaged

                else
                    succeed start
            )


damaged : String
damaged =
    "it is damaged"


tooOld : String
tooOld =
    "its sound is a kind of Vorbis from before version 1.0, which can't be played"


{-| What each of the first three packets starts with.
-}
parseName : Int -> Parser ()
parseName packetNumber =
    times 7 (bitsOf 8)
        |> andThen
            (\found ->
                if found == packetNumber :: vorbis then
                    succeed ()

                else
                    fail damaged
            )


{-| The third packet.
-}
parseSetup : Start -> Parser Setup
parseSetup start =
    parseName 5
        |> andThen (\() -> listOf 8 parseBook)
        |> andThen
            (\books ->
                -- Something that was never used
                listOf 6 (bitsOf 16)
                    |> andThen (\_ -> listOf 6 (parseFloor books))
                    |> andThen
                        (\floors ->
                            listOf 6 (parseResidue books)
                                |> andThen (\residues -> listOf 6 (parseMapping start.channels floors residues))
                        )
            )
        |> andThen (\mappings -> listOf 6 (parseMode mappings))
        |> andThen
            (\modes ->
                flag
                    |> andThen
                        (\isEnd ->
                            if isEnd then
                                succeed
                                    { sampleRate = start.sampleRate
                                    , channels = start.channels
                                    , short = blockKind start.shortBits
                                    , long = blockKind start.longBits
                                    , modes = modes
                                    , modeBits = bitsFor (Array.length modes - 1)
                                    , shares = shares start.channels
                                    }

                            else
                                fail damaged
                        )
            )


blockKind : Int -> BlockKind
blockKind bits =
    let
        half : Int
        half =
            2 ^ (bits - 1)
    in
    { size = 2 * half
    , transform = CosineTransform.transform { size = half, volume = 1 }
    , fade = FlatArray.initialize half (\i -> sin (pi / 2 * sin (pi * (toFloat i + 0.5) / toFloat (2 * half)) ^ 2))
    }


{-| What each channel adds to the left and the right. More than two (a film's) are mixed as is usual: the
ones in front, then the middle and the ones behind at 0.7, all quieter so that nothing gets too loud. The low
tones are left out.
-}
shares : Int -> List ( Float, Float )
shares channels =
    let
        places : List ( Float, Float )
        places =
            case channels of
                3 ->
                    [ left, middle, right ]

                4 ->
                    [ left, right, behindLeft, behindRight ]

                5 ->
                    [ left, middle, right, behindLeft, behindRight ]

                6 ->
                    [ left, middle, right, behindLeft, behindRight, low ]

                7 ->
                    [ left, middle, right, behindLeft, behindRight, middle, low ]

                8 ->
                    [ left, middle, right, behindLeft, behindRight, behindLeft, behindRight, low ]

                _ ->
                    []

        left : ( Float, Float )
        left =
            ( 1, 0 )

        right : ( Float, Float )
        right =
            ( 0, 1 )

        middle : ( Float, Float )
        middle =
            ( sqrt 0.5, sqrt 0.5 )

        behindLeft : ( Float, Float )
        behindLeft =
            ( sqrt 0.5, 0 )

        behindRight : ( Float, Float )
        behindRight =
            ( 0, sqrt 0.5 )

        low : ( Float, Float )
        low =
            ( 0, 0 )

        loudest : Float
        loudest =
            List.map Tuple.first places |> List.sum |> max 1
    in
    List.map (\( toLeft, toRight ) -> ( toLeft / loudest, toRight / loudest )) places


parseMode : Array Mapping -> Parser Mode
parseMode mappings =
    flag
        |> andThen
            (\isLong ->
                -- Two numbers that are always 0
                bitsOf 32
                    |> andThen (\_ -> bitsOf 8)
                    |> andThen (\index -> fromArray index mappings)
                    |> map (\mapping -> { isLong = isLong, mapping = mapping })
            )


{-| Something the file says the number of.
-}
fromArray : Int -> Array a -> Parser a
fromArray index array =
    case Array.get index array of
        Just value ->
            succeed value

        Nothing ->
            fail damaged


parseMapping : Int -> Array Floor -> Array Residue -> Parser Mapping
parseMapping channels floors residues =
    let
        channelBits : Int
        channelBits =
            bitsFor (channels - 1)

        ifSet : a -> Parser a -> Parser a
        ifSet otherwise parser =
            flag
                |> andThen
                    (\isSet ->
                        if isSet then
                            parser

                        else
                            succeed otherwise
                    )

        parsePair : Parser ( Int, Int )
        parsePair =
            bitsOf channelBits
                |> andThen
                    (\loud ->
                        bitsOf channelBits
                            |> andThen
                                (\difference ->
                                    if loud == difference || max loud difference >= channels then
                                        fail damaged

                                    else
                                        succeed ( loud, difference )
                                )
                    )

        parsePart : Parser ( Floor, Residue )
        parsePart =
            -- Something that was never used
            bitsOf 8
                |> andThen (\_ -> bitsOf 8)
                |> andThen (\floor -> fromArray floor floors)
                |> andThen
                    (\floor -> bitsOf 8 |> andThen (\residue -> fromArray residue residues) |> map (Tuple.pair floor))
    in
    bitsOf 16
        |> andThen
            (\kind ->
                if kind == 0 then
                    ifSet 1 (bitsOf 4 |> map (\n -> n + 1))

                else
                    fail damaged
            )
        |> andThen
            (\partCount ->
                ifSet [] (bitsOf 8 |> andThen (\n -> times (n + 1) parsePair))
                    |> andThen
                        (\pairs ->
                            bitsOf 2
                                |> andThen
                                    (\_ ->
                                        if partCount > 1 then
                                            times channels (bitsOf 4)

                                        else
                                            succeed (List.repeat channels 0)
                                    )
                                |> andThen
                                    (\partOfChannel ->
                                        times partCount parsePart
                                            |> andThen
                                                (\parts ->
                                                    forEach
                                                        partOfChannel
                                                        (\part ->
                                                            fromArray part (Array.fromList parts) |> map Tuple.first
                                                        )
                                                        |> map
                                                            (\channelFloors ->
                                                                { pairs = pairs
                                                                , floors = channelFloors
                                                                , residues =
                                                                    List.indexedMap
                                                                        (\part ( _, residue ) ->
                                                                            ( residue
                                                                            , List.indexedMap Tuple.pair partOfChannel
                                                                                |> List.filter
                                                                                    (\( _, other ) -> other == part)
                                                                                |> List.map Tuple.first
                                                                            )
                                                                        )
                                                                        parts
                                                                }
                                                            )
                                                )
                                    )
                        )
            )



-- CODEBOOKS


{-| Huffman codes, and the row of numbers that each stands for.
-}
type alias Book =
    { -- For each value of the next `fastBits` bits, the entry (`length + 64 * value`) of the code they start
      -- with, or 0 when it is longer
      fast : FlatArray Int
    , -- The codes in order, as 32-bit numbers whose first bit is the highest, and the entry of each
      starts : FlatArray Int
    , entries : FlatArray Int
    , -- How many numbers a row has
      width : Int
    , numbers : Numbers
    }


type Numbers
    = NoNumbers
      -- Every row that can be made of these (of this many) numbers, in order, the first changing fastest.
    | AllRows Int (FlatArray Float)
      -- The rows after each other
    | Rows (FlatArray Float)


fastBits : Int
fastBits =
    10


parseBook : Parser Book
parseBook =
    bitsOf 24
        |> andThen
            (\name ->
                if name == 0x00564342 then
                    bitsOf 16

                else
                    fail damaged
            )
        |> andThen (\width -> bitsOf 24 |> map (Tuple.pair width))
        |> andThen
            (\( width, entryCount ) ->
                if width == 0 || entryCount == 0 || entryCount > 1000000 then
                    fail damaged

                else
                    flag
                        |> andThen
                            (\isOrdered ->
                                if isOrdered then
                                    bitsOf 5 |> andThen (\length -> parseOrderedLengths entryCount (length + 1) 0 [])

                                else
                                    flag |> andThen (parseLengths entryCount)
                            )
                        |> andThen
                            (\lengths ->
                                parseNumbers width entryCount
                                    |> map (makeBook width lengths)
                            )
            )


{-| The length of each entry's code, 0 for one that isn't used.
-}
parseLengths : Int -> Bool -> Parser (List Int)
parseLengths entryCount hasUnused words pos =
    let
        go : Int -> Int -> List Int -> Result String ( List Int, Int )
        go left start done =
            if left <= 0 then
                Ok ( List.reverse done, start )

            else if hasUnused then
                if peek words start 1 == 1 then
                    go (left - 1) (start + 6) (peek words (start + 1) 5 + 1 :: done)

                else
                    go (left - 1) (start + 1) (0 :: done)

            else
                go (left - 1) (start + 5) (peek words start 5 + 1 :: done)
    in
    go entryCount pos []


{-| The lengths when they only get longer: how many entries have each. `done` is the last one first.
-}
parseOrderedLengths : Int -> Int -> Int -> List Int -> Parser (List Int)
parseOrderedLengths entryCount length doneCount done =
    if doneCount >= entryCount then
        succeed (List.reverse done)

    else if length > 32 then
        fail damaged

    else
        bitsOf (bitsFor (entryCount - doneCount))
            |> andThen
                (\n ->
                    if n > entryCount - doneCount then
                        fail damaged

                    else
                        parseOrderedLengths entryCount (length + 1) (doneCount + n) (List.repeat n length ++ done)
                )


parseNumbers : Int -> Int -> Parser Numbers
parseNumbers width entryCount =
    let
        parseFloats : Int -> Parser { isSum : Bool, numbers : List Float }
        parseFloats n =
            bitsOf 32
                |> map toFloat32
                |> andThen
                    (\lowest ->
                        bitsOf 32
                            |> map toFloat32
                            |> andThen
                                (\gap ->
                                    bitsOf 4
                                        |> andThen
                                            (\bits ->
                                                flag
                                                    |> andThen
                                                        (\isSum ->
                                                            times n (bitsOf (bits + 1))
                                                                |> map
                                                                    (\found ->
                                                                        { isSum = isSum
                                                                        , numbers =
                                                                            List.map
                                                                                (\i -> toFloat i * gap + lowest)
                                                                                found
                                                                        }
                                                                    )
                                                        )
                                            )
                                )
                    )
    in
    bitsOf 4
        |> andThen
            (\kind ->
                case kind of
                    0 ->
                        succeed NoNumbers

                    1 ->
                        let
                            rowCount : Int
                            rowCount =
                                rootOf width entryCount 1
                        in
                        parseFloats rowCount
                            |> map
                                (\{ isSum, numbers } ->
                                    let
                                        array : FlatArray Float
                                        array =
                                            FlatArray.fromList numbers
                                    in
                                    if isSum then
                                        List.range 0 (entryCount - 1)
                                            |> List.concatMap (\entry -> sums (allRowsRow rowCount array width entry))
                                            |> FlatArray.fromList
                                            |> Rows

                                    else
                                        AllRows rowCount array
                                )

                    2 ->
                        if width * entryCount > 1000000 then
                            fail damaged

                        else
                            parseFloats (width * entryCount)
                                |> map
                                    (\{ isSum, numbers } ->
                                        if isSum then
                                            rowsOf width numbers [] |> List.concatMap sums |> FlatArray.fromList |> Rows

                                        else
                                            Rows (FlatArray.fromList numbers)
                                    )

                    _ ->
                        fail damaged
            )


allRowsRow : Int -> FlatArray Float -> Int -> Int -> List Float
allRowsRow rowCount numbers left entry =
    if left <= 0 then
        []

    else
        number (modBy rowCount entry) numbers :: allRowsRow rowCount numbers (left - 1) (entry // rowCount)


rowsOf : Int -> List Float -> List (List Float) -> List (List Float)
rowsOf width numbers rows =
    if List.isEmpty numbers then
        List.reverse rows

    else
        rowsOf width (List.drop (max 1 width) numbers) (List.take (max 1 width) numbers :: rows)


{-| Each number with all before it added.
-}
sums : List Float -> List Float
sums numbers =
    List.foldl (\n ( sum, done ) -> ( sum + n, sum + n :: done )) ( 0, [] ) numbers |> Tuple.second |> List.reverse


{-| The biggest number from this one on that gives at most `n` when multiplied `power` times.
-}
rootOf : Int -> Int -> Int -> Int
rootOf power n root =
    let
        isAtMost : Int -> Int -> Bool
        isAtMost left product =
            product <= n && (left <= 0 || isAtMost (left - 1) (product * (root + 1)))
    in
    if root < n && isAtMost power 1 then
        rootOf power n (root + 1)

    else
        root


{-| Vorbis's own 32-bit floats.
-}
toFloat32 : Int -> Float
toFloat32 bits =
    let
        high : Int
        high =
            bits // 65536

        size : Float
        size =
            toFloat (65536 * Bitwise.and 31 high + Bitwise.and 65535 bits)
                * 2
                ^ toFloat (Bitwise.and 1023 (Bitwise.shiftRightBy 5 high) - 788)
    in
    if high >= 32768 then
        -size

    else
        size


makeBook : Int -> List Int -> Numbers -> Book
makeBook width lengths numbers =
    let
        codes : List ( Int, Int )
        codes =
            giveCodes lengths 0 [ ( 0, 0 ) ] [] |> List.sortBy Tuple.first

        entries : FlatArray Int
        entries =
            List.map Tuple.second codes |> FlatArray.fromList

        -- The fast ones, by the bits the way codes are written
        inOrder : FlatArray Int
        inOrder =
            FlatArray.fromList (fastEntries 0 0 codes [])
    in
    { fast =
        FlatArray.initialize
            (2 ^ fastBits)
            (\bits -> at (Bitwise.shiftRightBy (16 - fastBits) (turned bits)) inOrder)
    , starts = List.map Tuple.first codes |> FlatArray.fromList
    , entries = entries
    , width = width
    , numbers = numbers
    }


{-| Each used entry's code (as in `Book.starts`) and entry: each in turn gets the lowest code of its length
that no other starts with. `free` has what is left of the codes: the start of each part (a length and a code),
the longest first; there is never more than one of a length.
-}
giveCodes : List Int -> Int -> List ( Int, Int ) -> List ( Int, Int ) -> List ( Int, Int )
giveCodes lengths value free done =
    case lengths of
        0 :: rest ->
            giveCodes rest (value + 1) free done

        length :: rest ->
            case List.filter (\( freeLength, _ ) -> freeLength <= length) free of
                ( freeLength, code ) :: shorter ->
                    giveCodes rest
                        (value + 1)
                        (List.filter (\( other, _ ) -> other > length) free
                            ++ List.map
                                (\other -> ( other, code + 2 ^ (32 - other) ))
                                (List.reverse (List.range (freeLength + 1) length))
                            ++ shorter
                        )
                        (( code, length + 64 * value ) :: done)

                [] ->
                    -- More codes than there can be: the file is damaged.
                    done

        [] ->
            done


{-| The entry of each number of `fastBits` bits, from this one on, for these codes in order. `entry` is the
one of the code before them.
-}
fastEntries : Int -> Int -> List ( Int, Int ) -> List Int -> List Int
fastEntries bits entry codes done =
    if bits >= 2 ^ fastBits then
        List.reverse done

    else
        let
            keep : () -> List Int
            keep () =
                fastEntries (bits + 1)
                    entry
                    codes
                    ((if Bitwise.and 63 entry <= fastBits then
                        entry

                      else
                        0
                     )
                        :: done
                    )
        in
        case codes of
            ( code, codeEntry ) :: rest ->
                if code <= bits * 2 ^ (32 - fastBits) then
                    fastEntries bits codeEntry rest done

                else
                    keep ()

            [] ->
                keep ()


{-| The entry of the code at this bit: `length + 64 * value`, 0 if there is none.
-}
lookUp : Words -> Book -> Int -> Int
lookUp words book pos =
    let
        fast : Int
        fast =
            at (peek words pos fastBits) book.fast
    in
    if fast > 0 then
        fast

    else
        at
            (Bits.findCode book.starts
                (65536 * turned (peek words pos 16) + turned (peek words (pos + 16) 16))
                0
                (FlatArray.length book.starts)
            )
            book.entries



-- FLOORS: how loud each line is, roughly


type alias Floor =
    { -- The kind of each part of the points
      parts : List FloorPart
    , -- What the heights are multiplied by, and how many there are
      multiplier : Int
    , range : Int
    , -- The points after the first two, in the order they are coded
      points : List FloorPoint
    , -- Where each point is (its line), with its number, from left to right
      order : List ( Int, Int )
    }


type alias FloorPart =
    { size : Int
    , -- The bits of the first book's value that say which of the others codes each point's height
      bits : Int
    , choice : Maybe Book
    , books : Array (Maybe Book)
    }


type alias FloorPoint =
    { x : Int
    , -- The nearest ones to the left and the right that are coded before it: their numbers and lines
      left : ( Int, Int )
    , right : ( Int, Int )
    }


parseFloor : Array Book -> Parser Floor
parseFloor books =
    let
        parsePart : Parser FloorPart
        parsePart =
            bitsOf 3
                |> andThen (\size -> bitsOf 2 |> map (\bits -> ( size + 1, bits )))
                |> andThen
                    (\( size, bits ) ->
                        (if bits == 0 then
                            succeed Nothing

                         else
                            bitsOf 8 |> andThen (\index -> fromArray index books) |> map Just
                        )
                            |> andThen
                                (\choice ->
                                    times (2 ^ bits) (bitsOf 8 |> andThen parseMaybeBook)
                                        |> map
                                            (\partBooks ->
                                                { size = size
                                                , bits = bits
                                                , choice = choice
                                                , books = Array.fromList partBooks
                                                }
                                            )
                                )
                    )

        -- One more than the book's number, and 0 for none
        parseMaybeBook : Int -> Parser (Maybe Book)
        parseMaybeBook index =
            if index == 0 then
                succeed Nothing

            else
                fromArray (index - 1) books |> map Just
    in
    bitsOf 16
        |> andThen
            (\kind ->
                case kind of
                    0 ->
                        fail tooOld

                    1 ->
                        bitsOf 5

                    _ ->
                        fail damaged
            )
        |> andThen (\partCount -> times partCount (bitsOf 4))
        |> andThen
            (\kinds ->
                times (1 + Maybe.withDefault -1 (List.maximum kinds)) parsePart
                    |> andThen (\parts -> forEach kinds (\kind -> fromArray kind (Array.fromList parts)))
            )
        |> andThen
            (\parts ->
                bitsOf 2
                    |> andThen
                        (\multiplier ->
                            bitsOf 4
                                |> andThen
                                    (\rangeBits ->
                                        times (List.map .size parts |> List.sum) (bitsOf rangeBits)
                                            |> andThen
                                                (\xs ->
                                                    let
                                                        order : List ( Int, Int )
                                                        order =
                                                            List.indexedMap
                                                                (\i x -> ( x, i ))
                                                                (0 :: 2 ^ rangeBits :: xs)
                                                                |> List.sort
                                                    in
                                                    if hasSame order then
                                                        fail damaged

                                                    else
                                                        succeed
                                                            { parts = parts
                                                            , multiplier = multiplier + 1
                                                            , range =
                                                                case multiplier of
                                                                    0 ->
                                                                        256

                                                                    1 ->
                                                                        128

                                                                    2 ->
                                                                        86

                                                                    _ ->
                                                                        64
                                                            , points = List.indexedMap (toPoint order) xs
                                                            , order = List.map (\( x, i ) -> ( i, x )) order
                                                            }
                                                )
                                    )
                        )
            )


hasSame : List ( Int, Int ) -> Bool
hasSame order =
    case order of
        ( first, _ ) :: ( second, i ) :: rest ->
            first == second || hasSame (( second, i ) :: rest)

        _ ->
            False


toPoint : List ( Int, Int ) -> Int -> Int -> FloorPoint
toPoint order index x =
    let
        -- The first two points are the ends.
        before : List ( Int, Int )
        before =
            List.filter (\( _, i ) -> i < index + 2) order

        toOther : Maybe ( Int, Int ) -> ( Int, Int )
        toOther found =
            case found of
                Just ( otherX, i ) ->
                    ( i, otherX )

                Nothing ->
                    ( 0, 0 )
    in
    { x = x
    , left = List.filter (\( other, _ ) -> other < x) before |> List.maximum |> toOther
    , right = List.filter (\( other, _ ) -> other > x) before |> List.minimum |> toOther
    }


type alias Height =
    { y : Int
    , -- Whether the floor goes through it, or it is only where the line between its neighbours is
      isCorner : Bool
    }


{-| The points of a packet's floor that it goes through, from left to right: line and height. Nothing if the
channel is silent.
-}
readFloor : Words -> Int -> Floor -> Int -> ( Maybe (List ( Int, Int )), Int )
readFloor words total floor pos =
    let
        endBits : Int
        endBits =
            bitsFor (floor.range - 1)

        ends : List Height
        ends =
            [ { y = peek words (pos + 1) endBits, isCorner = True }
            , { y = peek words (pos + 1 + endBits) endBits, isCorner = True }
            ]
    in
    if pos >= total || peek words pos 1 == 0 then
        ( Nothing, pos + 1 )

    else
        let
            ( coded, end ) =
                readHeights words floor.parts (pos + 1 + 2 * endBits) []
        in
        if end > total then
            ( Nothing, end )

        else
            let
                heights : Array Height
                heights =
                    placeHeights floor.range floor.points coded (Array.fromList ends)
            in
            ( List.filterMap
                (\( i, x ) ->
                    case Array.get i heights of
                        Just height ->
                            if height.isCorner then
                                Just ( x, height.y * floor.multiplier )

                            else
                                Nothing

                        Nothing ->
                            Nothing
                )
                floor.order
                |> Just
            , end
            )


{-| The coded number of each point after the first two.
-}
readHeights : Words -> List FloorPart -> Int -> List Int -> ( List Int, Int )
readHeights words parts pos done =
    case parts of
        part :: rest ->
            let
                choice : Int
                choice =
                    case part.choice of
                        Just book ->
                            lookUp words book pos

                        Nothing ->
                            0

                go : Int -> Int -> Int -> List Int -> ( List Int, Int )
                go left choices start heights =
                    if left <= 0 then
                        ( heights, start )

                    else
                        case
                            Array.get (Bitwise.and (Bitwise.shiftLeftBy part.bits 1 - 1) choices) part.books
                                |> Maybe.withDefault Nothing
                        of
                            Just book ->
                                let
                                    entry : Int
                                    entry =
                                        lookUp words book start
                                in
                                go
                                    (left - 1)
                                    (Bitwise.shiftRightBy part.bits choices)
                                    (start + Bitwise.and 63 entry)
                                    (entry // 64 :: heights)

                            Nothing ->
                                go (left - 1) (Bitwise.shiftRightBy part.bits choices) start (0 :: heights)

                ( after, end ) =
                    go part.size (choice // 64) (pos + Bitwise.and 63 choice) done
            in
            readHeights words rest end after

        [] ->
            ( List.reverse done, pos )


{-| The height of each point: what is coded is how far it is from the line between its neighbours, going up
and down in turn while there is room on both sides.
-}
placeHeights : Int -> List FloorPoint -> List Int -> Array Height -> Array Height
placeHeights range points coded heights =
    case points of
        point :: rest ->
            let
                heightOf : ( Int, Int ) -> Int
                heightOf ( i, _ ) =
                    Array.get i heights |> Maybe.map .y |> Maybe.withDefault 0

                between : Int
                between =
                    onLine
                        ( Tuple.second point.left, heightOf point.left )
                        ( Tuple.second point.right, heightOf point.right )
                        point.x

                room : Int
                room =
                    2 * min between (range - between)

                difference : Int
                difference =
                    List.head coded |> Maybe.withDefault 0

                y : Int
                y =
                    if difference >= room then
                        if range - between > between then
                            difference

                        else
                            range - 1 - difference

                    else if modBy 2 difference == 1 then
                        between - (difference + 1) // 2

                    else
                        between + difference // 2
            in
            placeHeights range
                rest
                (List.drop 1 coded)
                (if difference == 0 then
                    Array.push { y = between, isCorner = False } heights

                 else
                    heights
                        |> markCorner (Tuple.first point.left)
                        |> markCorner (Tuple.first point.right)
                        |> Array.push { y = clamp 0 (range - 1) y, isCorner = True }
                )

        [] ->
            heights


markCorner : Int -> Array Height -> Array Height
markCorner i heights =
    case Array.get i heights of
        Just height ->
            if height.isCorner then
                heights

            else
                Array.set i { height | isCorner = True } heights

        Nothing ->
            heights


{-| The height at `x` of the line between two points.
-}
onLine : ( Int, Int ) -> ( Int, Int ) -> Int -> Int
onLine ( startX, startY ) ( endX, endY ) x =
    -- `//` rounds towards 0, as it should here.
    startY + (endY - startY) * (x - startX) // max 1 (endX - startX)


{-| The lines, each as loud as the floor is there.
-}
applyFloor : Int -> List ( Int, Int ) -> FlatArray Float -> FlatArray Float
applyFloor size corners lines =
    let
        -- The parts of the floor between two corners, the last one first
        go : List ( Int, Int ) -> List ( ( Int, Int ), ( Int, Int ) ) -> List ( ( Int, Int ), ( Int, Int ) )
        go left done =
            case left of
                start :: end :: rest ->
                    go (end :: rest) (( start, end ) :: done)

                [ ( x, y ) ] ->
                    ( ( x, y ), ( max size (x + 1), y ) ) :: done

                [] ->
                    done

        multiply : ( Int, Int ) -> ( Int, Int ) -> Int -> List Float -> List Float
        multiply start end x done =
            if x < Tuple.first start then
                done

            else
                multiply start end (x - 1) (number x lines * number (onLine start end x) loudness :: done)
    in
    List.foldl (\( start, end ) done -> multiply start end (min size (Tuple.first end) - 1) done) [] (go corners [])
        |> FlatArray.fromList


{-| How loud each height is: from -140 dB to 0 dB, in equal steps. (The specification has these as a table.)
-}
loudness : FlatArray Float
loudness =
    FlatArray.initialize 256 (\i -> 1.0649863e-7 ^ (toFloat (255 - i) / 255))



-- RESIDUES: what the lines are, before the floor makes them as loud as they should be


type alias Residue =
    { -- The first line that is coded, and the one after the last
      start : Int
    , end : Int
    , -- How many lines a part has
      partSize : Int
    , -- Whether the channels are coded as one, their lines taking turns
      isInterleaved : Bool
    , -- What kind a part is: a value has the kinds of as many parts as this book's `width`
      kindBook : Book
    , -- For each kind, the books a part's lines are coded with, one after the other, each adding detail.
      books : Array (List (Maybe Book))
    }


parseResidue : Array Book -> Parser Residue
parseResidue books =
    let
        parseUses : Parser (List Bool)
        parseUses =
            bitsOf 3
                |> andThen
                    (\low ->
                        flag
                            |> andThen
                                (\hasHigh ->
                                    if hasHigh then
                                        bitsOf 5

                                    else
                                        succeed 0
                                )
                            |> map
                                (\high ->
                                    List.map
                                        (\bit -> Bitwise.and 1 (Bitwise.shiftRightBy bit (low + 8 * high)) == 1)
                                        (List.range 0 7)
                                )
                    )

        parseUsed : Bool -> Parser (Maybe Book)
        parseUsed isUsed =
            if isUsed then
                bitsOf 8 |> andThen (\index -> fromArray index books) |> map Just

            else
                succeed Nothing
    in
    bitsOf 16
        |> andThen
            (\kind ->
                case kind of
                    0 ->
                        fail tooOld

                    1 ->
                        succeed False

                    2 ->
                        succeed True

                    _ ->
                        fail damaged
            )
        |> andThen
            (\isInterleaved ->
                times 3 (bitsOf 24)
                    |> andThen
                        (\sizes ->
                            case sizes of
                                [ start, end, partSize ] ->
                                    bitsOf 6
                                        |> andThen
                                            (\kindCount ->
                                                bitsOf 8
                                                    |> andThen (\index -> fromArray index books)
                                                    |> andThen
                                                        (\kindBook ->
                                                            times (kindCount + 1) parseUses
                                                                |> andThen
                                                                    (\kinds ->
                                                                        forEach kinds (\uses -> forEach uses parseUsed)
                                                                    )
                                                                |> map
                                                                    (\kinds ->
                                                                        { start = start
                                                                        , end = end
                                                                        , partSize = partSize + 1
                                                                        , isInterleaved = isInterleaved
                                                                        , kindBook = kindBook
                                                                        , books =
                                                                            Array.fromList
                                                                                (List.map withoutLastUnused kinds)
                                                                        }
                                                                    )
                                                        )
                                            )

                                _ ->
                                    fail damaged
                        )
            )


withoutLastUnused : List (Maybe Book) -> List (Maybe Book)
withoutLastUnused books =
    List.foldr
        (\book after ->
            if book == Nothing && List.isEmpty after then
                []

            else
                book :: after
        )
        []
        books


{-| Some lines of a channel: what is known of them (nothing yet: empty), and the books still to come.
-}
type alias Part =
    { lines : List Float, books : List (Maybe Book) }


{-| The lines of some channels (`size` of each), and the bit after them.
-}
readResidue : Words -> Int -> Residue -> Int -> Int -> Int -> ( List (FlatArray Float), Int )
readResidue words total residue size channelCount pos =
    let
        partCount : Int
        partCount =
            max 0 (min size residue.end - residue.start) // residue.partSize

        ( first, firstEnd ) =
            readFirst words total residue channelCount partCount pos []

        ( parts, end ) =
            readRest words total residue.partSize 7 first firstEnd

        toLines : Int -> FlatArray Float
        toLines channel =
            (if channelCount == 1 then
                parts

             else
                List.indexedMap Tuple.pair parts
                    |> List.filter (\( i, _ ) -> modBy channelCount i == channel)
                    |> List.map Tuple.second
            )
                |> List.foldr
                    (\part after ->
                        if List.isEmpty part.lines then
                            zeros residue.partSize after

                        else
                            part.lines ++ after
                    )
                    []
                |> zeros (min size residue.start)
                |> FlatArray.fromList
    in
    ( List.map toLines (List.range 0 (channelCount - 1)), end )


zeros : Int -> List Float -> List Float
zeros n after =
    if n <= 0 then
        after

    else
        zeros (n - 1) (0 :: after)


{-| The kinds of all parts, and what the first books of each say. A part of each channel comes in turn.
`left` is how many there still are of a channel.
-}
readFirst : Words -> Int -> Residue -> Int -> Int -> Int -> List Part -> ( List Part, Int )
readFirst words total residue channelCount left pos done =
    if left <= 0 || pos >= total then
        ( List.reverse done, pos )

    else
        let
            ( kinds, kindsEnd ) =
                List.foldl
                    (\_ ( found, start ) ->
                        let
                            entry : Int
                            entry =
                                lookUp words residue.kindBook start
                        in
                        ( List.take left (digits residue.kindBook.width (Array.length residue.books) (entry // 64) [])
                            :: found
                        , start + Bitwise.and 63 entry
                        )
                    )
                    ( [], pos )
                    (List.range 1 channelCount)

            parts : List Part
            parts =
                takeTurns (residue.kindBook.width + 1) (List.reverse kinds)
                    |> List.map (\kind -> { lines = [], books = Array.get kind residue.books |> Maybe.withDefault [] })

            ( after, end ) =
                readParts words total residue.partSize parts kindsEnd done
        in
        if kindsEnd > total then
            ( List.reverse done, kindsEnd )

        else
            readFirst words total residue channelCount (left - max 1 residue.kindBook.width) end after


{-| A number's digits in this base, the highest first.
-}
digits : Int -> Int -> Int -> List Int -> List Int
digits n base value done =
    if n <= 0 then
        done

    else
        digits (n - 1) base (value // base) (modBy base value :: done)


{-| The first of each list, the second of each...
-}
takeTurns : Int -> List (List a) -> List a
takeTurns stepsLeft lists =
    if stepsLeft <= 0 then
        []

    else
        case lists of
            [ only ] ->
                only

            _ ->
                case List.filterMap List.head lists of
                    [] ->
                        []

                    heads ->
                        heads ++ takeTurns (stepsLeft - 1) (List.map (List.drop 1) lists)


{-| What the other books say (at most `left` for each part), going through all parts again for each.
-}
readRest : Words -> Int -> Int -> Int -> List Part -> Int -> ( List Part, Int )
readRest words total size left parts pos =
    if left <= 0 || pos >= total || List.all (\part -> List.isEmpty part.books) parts then
        ( parts, pos )

    else
        let
            ( after, end ) =
                readParts words total size parts pos []
        in
        readRest words total size (left - 1) (List.reverse after) end


{-| Adds what the next book of each part says, and puts them in front of `done`, the last first.
`size` is how many lines a part has.
-}
readParts : Words -> Int -> Int -> List Part -> Int -> List Part -> ( List Part, Int )
readParts words total size parts pos done =
    case parts of
        part :: rest ->
            case part.books of
                (Just book) :: books ->
                    let
                        ( lines, end ) =
                            addCoded words total book size part.lines pos []
                    in
                    readParts words total size rest end ({ lines = lines, books = books } :: done)

                Nothing :: books ->
                    readParts words total size rest pos ({ lines = part.lines, books = books } :: done)

                [] ->
                    readParts words total size rest pos (part :: done)

        [] ->
            ( done, pos )


{-| `left` lines (these, or zeros if there are none yet) with what is coded for them added. When the packet
ends before that, the other lines stay as they are, and the bit after them is past the packet's end.
-}
addCoded : Words -> Int -> Book -> Int -> List Float -> Int -> List Float -> ( List Float, Int )
addCoded words total book left lines pos done =
    if left <= 0 then
        ( List.reverse done, pos )

    else
        let
            entry : Int
            entry =
                lookUp words book pos

            end : Int
            end =
                pos + Bitwise.and 63 entry
        in
        if entry == 0 || end > total then
            ( List.foldl (::)
                (if List.isEmpty lines then
                    zeros left []

                 else
                    lines
                )
                done
            , total + 1
            )

        else
            let
                ( after, added ) =
                    case book.numbers of
                        AllRows rowCount numbers ->
                            addRow rowCount numbers (min left book.width) (entry // 64) lines done

                        Rows numbers ->
                            addNumbers numbers (min left book.width) (book.width * (entry // 64)) lines done

                        NoNumbers ->
                            addNumbers FlatArray.empty (min left book.width) 0 lines done
            in
            addCoded words total book (left - max 1 book.width) after end added


{-| Moves `left` lines to `done`, each with the next of `AllRows`' row `row` added.
-}
addRow : Int -> FlatArray Float -> Int -> Int -> List Float -> List Float -> ( List Float, List Float )
addRow rowCount numbers left row lines done =
    if left <= 0 then
        ( lines, done )

    else
        case lines of
            line :: rest ->
                addRow
                    rowCount
                    numbers
                    (left - 1)
                    (row // rowCount)
                    rest
                    (line + number (modBy rowCount row) numbers :: done)

            [] ->
                addRow rowCount numbers (left - 1) (row // rowCount) [] (number (modBy rowCount row) numbers :: done)


{-| The same with the numbers from this one on.
-}
addNumbers : FlatArray Float -> Int -> Int -> List Float -> List Float -> ( List Float, List Float )
addNumbers numbers left i lines done =
    if left <= 0 then
        ( lines, done )

    else
        case lines of
            line :: rest ->
                addNumbers numbers (left - 1) (i + 1) rest (line + number i numbers :: done)

            [] ->
                addNumbers numbers (left - 1) (i + 1) [] (number i numbers :: done)



-- PACKETS TO WAVES


{-| A packet's sound, which only the end of the block before it and the start of the next make complete.
-}
type alias Block =
    { kind : BlockKind
    , -- For each channel what `CosineTransform` gives, which has each half of its samples (`rising` and
      -- `falling`) in it; empty if the channel is silent
      waves : List (FlatArray Float)
    }


{-| Nothing if it isn't a packet of sound.
-}
decodePacket : Setup -> Bytes -> Maybe Block
decodePacket setup packet =
    let
        words : Words
        words =
            toWords packet
    in
    if Bytes.width packet == 0 then
        Nothing

    else
        modeOf setup (peek words 0 8)
            |> Maybe.map
                (\mode ->
                    let
                        kind : BlockKind
                        kind =
                            if mode.isLong then
                                setup.long

                            else
                                setup.short

                        start : Int
                        start =
                            1
                                + setup.modeBits
                                + (if mode.isLong then
                                    -- Whether the blocks around it are long, which they say too
                                    2

                                   else
                                    0
                                  )
                    in
                    { kind = kind, waves = readWaves words (8 * Bytes.width packet) kind mode.mapping start }
                )


readWaves : Words -> Int -> BlockKind -> Mapping -> Int -> List (FlatArray Float)
readWaves words total kind mapping pos =
    let
        half : Int
        half =
            kind.size // 2

        ( floors, floorsEnd ) =
            List.foldl
                (\floor ( done, start ) ->
                    readFloor words total floor start |> Tuple.mapFirst (\corners -> corners :: done)
                )
                ( [], pos )
                mapping.floors
                |> Tuple.mapFirst List.reverse

        withFloor : Set Int
        withFloor =
            List.indexedMap Tuple.pair floors
                |> List.filter (\( _, corners ) -> corners /= Nothing)
                |> List.map Tuple.first
                |> Set.fromList

        -- Of a pair, both are coded if one is.
        isCoded : Int -> Bool
        isCoded channel =
            Set.member channel withFloor
                || List.any
                    (\( loud, difference ) ->
                        (channel == loud && Set.member difference withFloor)
                            || (channel == difference && Set.member loud withFloor)
                    )
                    mapping.pairs

        lines : Dict Int (FlatArray Float)
        lines =
            List.foldl
                (\( residue, channels ) ( done, start ) ->
                    if residue.isInterleaved then
                        if List.any isCoded channels then
                            let
                                ( found, end ) =
                                    readResidue words total residue (half * List.length channels) 1 start

                                all : FlatArray Float
                                all =
                                    List.head found |> Maybe.withDefault FlatArray.empty
                            in
                            ( List.indexedMap Tuple.pair channels
                                |> List.foldl
                                    (\( i, channel ) ->
                                        Dict.insert
                                            channel
                                            (FlatArray.initialize
                                                half
                                                (\line -> number (line * List.length channels + i) all)
                                            )
                                    )
                                    done
                            , end
                            )

                        else
                            ( done, start )

                    else
                        let
                            coded : List Int
                            coded =
                                List.filter isCoded channels

                            ( found, end ) =
                                readResidue words total residue half (List.length coded) start
                        in
                        ( List.map2 Tuple.pair coded found
                            |> List.foldl (\( channel, channelLines ) -> Dict.insert channel channelLines) done
                        , end
                        )
                )
                ( Dict.empty, floorsEnd )
                mapping.residues
                |> Tuple.first

        apart : Dict Int (FlatArray Float)
        apart =
            List.foldr (takeApart half) lines mapping.pairs
    in
    List.indexedMap
        (\channel floor ->
            case ( floor, Dict.get channel apart ) of
                ( Just corners, Just channelLines ) ->
                    CosineTransform.cosines kind.transform 0 (applyFloor half corners channelLines)

                _ ->
                    FlatArray.empty
        )
        floors


{-| Two channels from the loud one's lines and their difference, which is to be taken from the one or the
other depending on their signs.
-}
takeApart : Int -> ( Int, Int ) -> Dict Int (FlatArray Float) -> Dict Int (FlatArray Float)
takeApart half ( loud, difference ) lines =
    let
        loudLines : FlatArray Float
        loudLines =
            Dict.get loud lines |> Maybe.withDefault FlatArray.empty

        differenceLines : FlatArray Float
        differenceLines =
            Dict.get difference lines |> Maybe.withDefault FlatArray.empty

        other : Float -> Float -> Float
        other m d =
            if (m > 0) == (d > 0) then
                m - d

            else
                m + d
    in
    if FlatArray.isEmpty loudLines && FlatArray.isEmpty differenceLines then
        lines

    else
        lines
            |> Dict.insert loud
                (FlatArray.initialize half
                    (\i ->
                        let
                            d : Float
                            d =
                                number i differenceLines
                        in
                        if d > 0 then
                            number i loudLines

                        else
                            other (number i loudLines) d
                    )
                )
            |> Dict.insert difference
                (FlatArray.initialize half
                    (\i ->
                        let
                            d : Float
                            d =
                                number i differenceLines
                        in
                        if d > 0 then
                            other (number i loudLines) d

                        else
                            number i loudLines
                    )
                )


{-| The samples from the middle of a block to the middle of the next, the channels interleaved.
-}
samplesOf : List ( Float, Float ) -> Block -> Block -> FlatArray Float
samplesOf mixed before now =
    let
        length : Int
        length =
            (before.kind.size + now.kind.size) // 4

        -- How the blocks fade into each other, which is as long as half of the shorter one.
        fade : FlatArray Float
        fade =
            if before.kind.size < now.kind.size then
                before.kind.fade

            else
                now.kind.fade

        fadeLength : Int
        fadeLength =
            FlatArray.length fade

        fadeAt : Int
        fadeAt =
            before.kind.size // 4 - fadeLength // 2

        channels : List (FlatArray Float)
        channels =
            List.map2
                (\beforeWaves waves ->
                    if FlatArray.isEmpty beforeWaves && FlatArray.isEmpty waves then
                        FlatArray.empty

                    else
                        FlatArray.initialize length
                            (\i ->
                                let
                                    inFade : Int
                                    inFade =
                                        i - fadeAt
                                in
                                if inFade < 0 then
                                    falling before.kind beforeWaves i

                                else if inFade < fadeLength then
                                    falling before.kind beforeWaves i
                                        * number (fadeLength - 1 - inFade) fade
                                        + rising now.kind waves (i - (before.kind.size - now.kind.size) // 4)
                                        * number inFade fade

                                else
                                    rising now.kind waves (i - (before.kind.size - now.kind.size) // 4)
                            )
                )
                before.waves
                now.waves
    in
    case channels of
        [ only ] ->
            if FlatArray.isEmpty only then
                FlatArray.repeat length 0

            else
                only

        [ left, right ] ->
            interleave length left right

        _ ->
            interleave length (mixTo length Tuple.first mixed channels) (mixTo length Tuple.second mixed channels)


interleave : Int -> FlatArray Float -> FlatArray Float -> FlatArray Float
interleave length left right =
    FlatArray.initialize (2 * length)
        (\i ->
            if Bitwise.and i 1 == 0 then
                number (Bitwise.shiftRightBy 1 i) left

            else
                number (Bitwise.shiftRightBy 1 i) right
        )


mixTo : Int -> (( Float, Float ) -> Float) -> List ( Float, Float ) -> List (FlatArray Float) -> FlatArray Float
mixTo length side mixed channels =
    let
        parts : List ( Float, FlatArray Float )
        parts =
            List.map2 (\share channel -> ( side share, channel )) mixed channels
                |> List.filter (\( share, _ ) -> share > 0)
    in
    FlatArray.initialize length (\i -> List.foldl (\( share, channel ) sum -> sum + share * number i channel) 0 parts)


{-| A sample of the first half of a block, before it is faded in, and one of the second half.
-}
rising : BlockKind -> FlatArray Float -> Int -> Float
rising kind waves i =
    let
        quarter : Int
        quarter =
            kind.size // 4
    in
    if i < quarter then
        number (i + quarter) waves

    else
        -(number (3 * quarter - 1 - i) waves)


falling : BlockKind -> FlatArray Float -> Int -> Float
falling kind waves i =
    let
        quarter : Int
        quarter =
            kind.size // 4
    in
    if i < quarter then
        -(number (quarter - 1 - i) waves)

    else
        -(number (i - quarter) waves)



-- PLAYING


{-| Decodes the file's blocks one after another.
-}
type Decoder
    = Decoder State
      -- The file has changed since `info` read it.
    | Broken


type alias State =
    { setup : Setup
    , packets : Ogg.Packets
    , -- The last packet decoded
      before : Maybe Block
    , -- The samples after those given so far, the channels interleaved, but for the first `skip` (of each
      -- channel), which aren't to be given
      ready : FlatArray Float
    , skip : Int
    }


{-| A decoder whose next block is this one.
-}
startAt : Ogg.Read -> Info -> Int -> Decoder
startAt read file block =
    let
        target : Int
        target =
            block * samplesPerBlock file.sampleRate
    in
    case readSetup read file.stream of
        Ok ( setup, firstPackets ) ->
            case List.filter (\point -> point.samples <= target) file.points |> List.reverse of
                point :: _ ->
                    case Ogg.fromPage read file.stream point.page of
                        Just packets ->
                            Decoder (skipTo maxPackets read setup target packets Nothing point.samples)

                        Nothing ->
                            Broken

                [] ->
                    Decoder (skipTo maxPackets read setup target firstPackets Nothing 0)

        Err _ ->
            Broken


{-| Goes through packets up to the one that gives this sample, without decoding any but the last one before
it. `samples` is how many there are before the end of `before`.
-}
skipTo : Int -> Ogg.Read -> Setup -> Int -> Ogg.Packets -> Maybe ( Ogg.Packet, Int ) -> Int -> State
skipTo stepsLeft read setup target packets before samples =
    let
        here : () -> State
        here () =
            { setup = setup
            , packets = packets
            , before = before |> Maybe.andThen (\( packet, _ ) -> decodePacket setup (Ogg.bytes read packet))
            , ready = FlatArray.empty
            , skip = target - samples
            }
    in
    if stepsLeft <= 0 then
        here ()

    else
        case Ogg.next read packets of
            Just ( packet, after ) ->
                case blockSize read setup packet of
                    Just size ->
                        let
                            end : Int
                            end =
                                samples + samplesBetween (Maybe.map Tuple.second before) size
                        in
                        if end > target then
                            here ()

                        else
                            skipTo (stepsLeft - 1) read setup target after (Just ( packet, size )) end

                    Nothing ->
                        skipTo (stepsLeft - 1) read setup target after before samples

            Nothing ->
                here ()


{-| The next block's samples (from -1 to 1, or a little past them, the channels interleaved), and the decoder
after it; Nothing at the end of the file.
-}
next : Ogg.Read -> Info -> Decoder -> Maybe ( FlatArray Float, Decoder )
next read file decoder =
    case decoder of
        Decoder state ->
            let
                start : Int
                start =
                    file.channels * state.skip

                end : Int
                end =
                    start + file.channels * samplesPerBlock file.sampleRate

                filled : State
                filled =
                    fill maxPackets read end state

                samples : FlatArray Float
                samples =
                    FlatArray.slice start end filled.ready
            in
            if FlatArray.isEmpty samples then
                Nothing

            else
                Just
                    ( samples
                    , Decoder
                        { filled | ready = FlatArray.slice end (FlatArray.length filled.ready) filled.ready, skip = 0 }
                    )

        Broken ->
            Nothing


{-| Decodes packets until there are this many numbers in `ready`, or no more packets.
-}
fill : Int -> Ogg.Read -> Int -> State -> State
fill stepsLeft read length state =
    if stepsLeft <= 0 then
        state

    else if FlatArray.length state.ready >= length then
        state

    else
        case Ogg.next read state.packets of
            Just ( packet, after ) ->
                case decodePacket state.setup (Ogg.bytes read packet) of
                    Just block ->
                        fill (stepsLeft - 1)
                            read
                            length
                            { state
                                | packets = after
                                , before = Just block
                                , ready =
                                    case state.before of
                                        Just before ->
                                            FlatArray.append state.ready (samplesOf state.setup.shares before block)

                                        Nothing ->
                                            state.ready
                            }

                    Nothing ->
                        fill (stepsLeft - 1) read length { state | packets = after }

            Nothing ->
                state
