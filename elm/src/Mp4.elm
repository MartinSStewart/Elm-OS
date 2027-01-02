module Mp4 exposing
    ( isMp4, tracks, Tracks, VideoTrack, AudioTrack
    , sampleAt, pictureAt, keyPictureAt, Sample, Picture
    , videoInPieces, audioInPieces, Pieces, Piece, lengthOf, pieceAt, readyUntil, picturesIn
    )

{-| Reads MP4 files (ISO 14496-12, and QuickTime's `.mov`, which it comes from): what tracks a
video or a sound file has, and where each of their pictures and pieces of sound is.

The file is read through a function that gives a part of it, so it never has to be in memory
whole. Its description of where things are is packed in a way that is slow to look something up
in, so `tracks` goes through it once and makes a table with a fixed number of bytes for each
sample (what MP4 calls a picture or a piece of sound).

Read are H.264 video of the usual kind (8 bits, 4:2:0) and AAC sound, the pair almost every MP4 has.

Streaming services send a file in fragments, each with some seconds of it and a description of its own. `tracks` doesn't
read those: `videoInPieces` and `audioInPieces` read the start of one, which says where the pieces are, and `picturesIn`
each piece as it comes.

@docs isMp4, tracks, Tracks, VideoTrack, AudioTrack
@docs sampleAt, pictureAt, keyPictureAt, Sample, Picture
@docs videoInPieces, audioInPieces, Pieces, Piece, lengthOf, pieceAt, readyUntil, picturesIn

-}

import Array exposing (Array)
import Bitwise
import ByteWords
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Duration exposing (Duration)
import FlatArray exposing (FlatArray)
import LargeData exposing (LargeData)


type alias Tracks =
    { video : Maybe (Result String VideoTrack)
    , audio : Maybe (Result String AudioTrack)
    }


type alias VideoTrack =
    { -- Of the pictures, in pixels as they are to be shown before they are turned, so an anamorphic one's
      -- width isn't that of its picture
      width : Int
    , height : Int
    , -- Quarter turns clockwise to show it with, as phones record
      turns : Int
    , -- The colours of HD video (BT.709), not of older video (BT.601)
      bt709 : Bool
    , -- They use all of 0 to 255, not 16 to 235
      fullRange : Bool
    , -- H.264's parameter sets, each with a start code
      parameterSets : Bytes
    , -- How many bytes the length in front of each part of a picture takes
      lengthSize : Int
    , duration : Duration
    , pictureCount : Int
    , -- `pictureSize` bytes a picture, in the order they are to be decoded in: see `pictureAt`
      table : LargeData Bytes
    }


type alias AudioTrack =
    { -- What an AAC decoder has to know (ISO 14496-3's AudioSpecificConfig)
      config : Bytes
    , -- How far into the sound the file starts
      start : Duration
    , duration : Duration
    , sampleCount : Int
    , -- `sampleSize` bytes a piece: see `sampleAt`
      table : LargeData Bytes
    }


{-| Where in the file a sample is.
-}
type alias Sample =
    { offset : Int, size : Int }


type alias Picture =
    { offset : Int
    , size : Int
    , -- When it is shown
      time : Duration
    , -- The last picture before this one, or this one, that can be decoded on its own: where to
      -- start decoding to get this one
      key : Int
    }


pictureSize : Int
pictureSize =
    16


sampleSize : Int
sampleSize =
    8


{-| Times in a table are in ten thousandths of a second.
-}
ticks : Int
ticks =
    10000


sampleAt : Int -> LargeData Bytes -> Maybe Sample
sampleAt index table =
    Bytes.Decode.decode
        (Bytes.Decode.map2 Sample u32 u32)
        (LargeData.slice (index * sampleSize) ((index + 1) * sampleSize) table)


pictureAt : Int -> LargeData Bytes -> Maybe Picture
pictureAt index table =
    Bytes.Decode.decode
        (Bytes.Decode.map4
            (\offset size time key ->
                { offset = offset
                , size = size
                , time = Duration.milliseconds (toFloat time * 1000 / toFloat ticks)
                , key = key
                }
            )
            u32
            u32
            u32
            u32
        )
        (LargeData.slice (index * pictureSize) ((index + 1) * pictureSize) table)


{-| The last picture at or before this time that can be decoded on its own, or the first one of the video.
-}
keyPictureAt : Duration -> VideoTrack -> Int
keyPictureAt time track =
    let
        keyOf : Int -> Int
        keyOf index =
            pictureAt index track.table |> Maybe.map .key |> Maybe.withDefault 0

        isBefore : Int -> Bool
        isBefore index =
            case pictureAt (keyOf index) track.table of
                Just picture ->
                    Duration.inMilliseconds picture.time <= Duration.inMilliseconds time

                Nothing ->
                    False

        -- The last picture with a key at or before the time is at `low` or after, and before `high`.
        search : Int -> Int -> Int
        search low high =
            if high - low <= 1 then
                keyOf low

            else
                let
                    middle : Int
                    middle =
                        low + (high - low) // 2
                in
                if isBefore middle then
                    search middle high

                else
                    search low middle
    in
    search 0 (max 1 track.pictureCount)



-- BOXES


type alias Box =
    { name : String, content : Bytes }


{-| Whether some bytes start as an MP4 file does.
-}
isMp4 : LargeData Bytes -> Bool
isMp4 file =
    case
        Bytes.Decode.decode
            (Bytes.Decode.map2 (\_ name -> name) u32 (Bytes.Decode.string 4))
            (LargeData.slice 0 8 file)
    of
        Just name ->
            List.member name [ "ftyp", "moov", "wide" ]

        Nothing ->
            False


{-| The content of the file's first box with this name, of the ones that aren't in another.
-}
fileBox : String -> Int -> LargeData Bytes -> Maybe Bytes
fileBox name pos file =
    if pos >= LargeData.width file then
        Nothing

    else
        let
            header : Bytes.Decode.Decoder { size : Int, name : String, start : Int }
            header =
                Bytes.Decode.map4
                    (\size found high low ->
                        if size == 1 then
                            { size = high * 4294967296 + low, name = found, start = 16 }

                        else if size == 0 then
                            { size = LargeData.width file - pos, name = found, start = 8 }

                        else
                            { size = size, name = found, start = 8 }
                    )
                    u32
                    (Bytes.Decode.string 4)
                    u32
                    u32
        in
        case Bytes.Decode.decode header (LargeData.slice pos (pos + 16) file) of
            Just box ->
                if box.name == name then
                    Just (LargeData.slice (pos + box.start) (pos + box.size) file)

                else if box.size < box.start then
                    Nothing

                else
                    fileBox name (max (pos + 1) (pos + box.size)) file

            Nothing ->
                Nothing


{-| The boxes in a box, up to one that isn't whole.
-}
boxes : Bytes -> List Box
boxes bytes =
    let
        step : ( Int, List Box ) -> Bytes.Decode.Decoder (Bytes.Decode.Step ( Int, List Box ) (List Box))
        step ( left, found ) =
            if left < 8 then
                Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse found))

            else
                Bytes.Decode.map2 Tuple.pair u32 (Bytes.Decode.string 4)
                    |> Bytes.Decode.andThen
                        (\( size, name ) ->
                            if size < 8 || size > left then
                                Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse found))

                            else
                                Bytes.Decode.map
                                    (\content ->
                                        Bytes.Decode.Loop ( left - size, { name = name, content = content } :: found )
                                    )
                                    (Bytes.Decode.bytes (size - 8))
                        )
    in
    Bytes.Decode.decode (Bytes.Decode.loop ( Bytes.width bytes, [] ) step) bytes |> Maybe.withDefault []


{-| The content of the box that these names lead to, from box to box.
-}
inside : List String -> Bytes -> Maybe Bytes
inside path bytes =
    case path of
        name :: rest ->
            boxes bytes
                |> List.filter (\box -> box.name == name)
                |> List.head
                |> Maybe.andThen (\box -> inside rest box.content)

        [] ->
            Just bytes


u8 : Bytes.Decode.Decoder Int
u8 =
    Bytes.Decode.unsignedInt8


u16 : Bytes.Decode.Decoder Int
u16 =
    Bytes.Decode.unsignedInt16 Bytes.BE


u32 : Bytes.Decode.Decoder Int
u32 =
    Bytes.Decode.unsignedInt32 Bytes.BE


u64 : Bytes.Decode.Decoder Int
u64 =
    Bytes.Decode.map2 (\high low -> high * 4294967296 + low) u32 u32


skip : Int -> Bytes.Decode.Decoder a -> Bytes.Decode.Decoder a
skip count decoder =
    Bytes.Decode.map2 (\_ a -> a) (Bytes.Decode.bytes count) decoder


drop : Int -> Bytes -> Bytes
drop count bytes =
    Bytes.Decode.decode (skip count (Bytes.Decode.bytes (max 0 (Bytes.width bytes - count)))) bytes
        |> Maybe.withDefault (Bytes.Encode.encode (Bytes.Encode.sequence []))


{-| Bytes as 32-bit numbers, the first byte the highest.
-}
numbers : Bytes -> FlatArray Int
numbers bytes =
    FlatArray.map
        (\word ->
            Bitwise.and 255 word
                * 16777216
                + Bitwise.and 255 (Bitwise.shiftRightZfBy 8 word)
                * 65536
                + Bitwise.and 255 (Bitwise.shiftRightZfBy 16 word)
                * 256
                + Bitwise.and 255 (Bitwise.shiftRightZfBy 24 word)
        )
        (ByteWords.fromBytes bytes)


get : Int -> FlatArray Int -> Int
get index array =
    FlatArray.get index array |> Maybe.withDefault 0


{-| A 32-bit number that can be negative.
-}
signed : Int -> Int
signed n =
    if n >= 2147483648 then
        n - 4294967296

    else
        n



-- TRACKS


{-| The first video and the first sound of a file, each with an error if it can't be played. The error of
the whole says what is wrong with the file, as in "it isn't an MP4 file".
-}
tracks : LargeData Bytes -> Result String Tracks
tracks file =
    case fileBox "moov" 0 file of
        Just moov ->
            let
                all : List Box
                all =
                    boxes moov

                movieTicks : Int
                movieTicks =
                    inside [ "mvhd" ] moov |> Maybe.andThen timeScale |> Maybe.map Tuple.first |> Maybe.withDefault 1000

                ofKind : String -> List Bytes
                ofKind kind =
                    List.filter (\box -> box.name == "trak" && trackKind box.content == Just kind) all
                        |> List.map .content
            in
            if List.any (\box -> box.name == "mvex") all then
                Err "it is an MP4 file in fragments, which can't be played as a whole file"

            else
                Ok
                    { video = List.head (ofKind "vide") |> Maybe.map (videoTrack { inPieces = False } movieTicks)
                    , audio = List.head (ofKind "soun") |> Maybe.map (audioTrack movieTicks)
                    }

        Nothing ->
            if isMp4 file then
                Err "the file isn't whole"

            else
                Err "it isn't an MP4 file"


trackKind : Bytes -> Maybe String
trackKind track =
    inside [ "mdia", "hdlr" ] track |> Maybe.andThen (Bytes.Decode.decode (skip 8 (Bytes.Decode.string 4)))


{-| How many ticks a second has in a movie's or a track's times, and its length in them.
-}
timeScale : Bytes -> Maybe ( Int, Int )
timeScale header =
    Bytes.Decode.decode
        (u8
            |> Bytes.Decode.andThen
                (\version ->
                    if version == 1 then
                        skip 19 (Bytes.Decode.map2 Tuple.pair u32 u64)

                    else
                        skip 11 (Bytes.Decode.map2 Tuple.pair u32 u32)
                )
        )
        header
        |> Maybe.map (Tuple.mapFirst (max 1))


{-| Where in the track, in its ticks, the movie starts (its edit list says): less than 0 when the track
starts later than the movie. Edits in the middle aren't followed.
-}
editStart : Int -> Int -> Bytes -> Int
editStart movieTicks trackTicks track =
    let
        edit : Int -> Bytes.Decode.Decoder ( Int, Int )
        edit version =
            if version == 1 then
                Bytes.Decode.map4 (\length high low _ -> ( length, signed high * 4294967296 + low )) u64 u32 u32 u32

            else
                Bytes.Decode.map3 (\length start _ -> ( length, signed start )) u32 u32 u32

        edits : List ( Int, Int )
        edits =
            inside [ "edts", "elst" ] track
                |> Maybe.andThen
                    (Bytes.Decode.decode
                        (Bytes.Decode.map2 Tuple.pair u8 (skip 3 u32)
                            |> Bytes.Decode.andThen
                                (\( version, count ) ->
                                    case count of
                                        0 ->
                                            Bytes.Decode.succeed []

                                        1 ->
                                            Bytes.Decode.map List.singleton (edit version)

                                        _ ->
                                            Bytes.Decode.map2 (\a b -> [ a, b ]) (edit version) (edit version)
                                )
                        )
                    )
                |> Maybe.withDefault []

        -- An empty one, at time -1, is a wait before the track.
        wait : Int -> Int
        wait length =
            length * trackTicks // movieTicks
    in
    case edits of
        ( length, start ) :: rest ->
            if start == -1 then
                (List.head rest |> Maybe.map Tuple.second |> Maybe.withDefault 0) - wait length

            else
                start

        [] ->
            0


{-| The first description of how a track's samples are coded: its name, its fields and the
boxes after them.
-}
sampleEntry : Bytes -> Maybe Box
sampleEntry sampleTable =
    inside [ "stsd" ] sampleTable |> Maybe.andThen (\content -> List.head (boxes (drop 8 content)))


videoTrack : { inPieces : Bool } -> Int -> Bytes -> Result String VideoTrack
videoTrack { inPieces } movieTicks track =
    case
        Maybe.map2
            Tuple.pair
            (inside [ "mdia", "mdhd" ] track |> Maybe.andThen timeScale)
            (inside [ "mdia", "minf", "stbl" ] track)
    of
        Just ( ( trackTicks, length ), sampleTable ) ->
            case sampleEntry sampleTable of
                Just entry ->
                    if entry.name /= "avc1" && entry.name /= "avc3" then
                        Err ("its video is " ++ codecName entry.name ++ ", and only H.264 can be played")

                    else
                        let
                            ( codedWidth, height ) =
                                Bytes.Decode.decode (skip 24 (Bytes.Decode.map2 Tuple.pair u16 u16)) entry.content
                                    |> Maybe.withDefault ( 0, 0 )

                            details : Bytes
                            details =
                                drop 78 entry.content

                            -- Pixels that aren't square.
                            width : Int
                            width =
                                case
                                    inside [ "pasp" ] details
                                        |> Maybe.andThen (Bytes.Decode.decode (Bytes.Decode.map2 Tuple.pair u32 u32))
                                of
                                    Just ( across, down ) ->
                                        if across > 0 && down > 0 then
                                            codedWidth * across // down

                                        else
                                            codedWidth

                                    Nothing ->
                                        codedWidth

                            colors : { bt709 : Bool, fullRange : Bool }
                            colors =
                                inside [ "colr" ] details
                                    |> Maybe.andThen (Bytes.Decode.decode readColors)
                                    |> Maybe.andThen identity
                                    |> Maybe.withDefault { bt709 = height >= 720, fullRange = False }
                        in
                        case inside [ "avcC" ] details |> Maybe.andThen (Bytes.Decode.decode readAvcConfig) of
                            Just (Ok { parameterSets, lengthSize }) ->
                                if codedWidth <= 0 || height <= 0 || width <= 0 then
                                    Err "its video has no size"

                                else
                                    let
                                        ( count, table ) =
                                            pictureTable
                                                { trackTicks = trackTicks
                                                , start = editStart movieTicks trackTicks track
                                                }
                                                sampleTable
                                    in
                                    if count == 0 && not inPieces then
                                        Err "its video has no pictures"

                                    else
                                        Ok
                                            { width = width
                                            , height = height
                                            , turns =
                                                inside [ "tkhd" ] track
                                                    |> Maybe.map quarterTurns
                                                    |> Maybe.withDefault 0
                                            , bt709 = colors.bt709
                                            , fullRange = colors.fullRange
                                            , parameterSets = parameterSets
                                            , lengthSize = lengthSize
                                            , duration = Duration.seconds (toFloat length / toFloat trackTicks)
                                            , pictureCount = count
                                            , table = LargeData.set table
                                            }

                            Just (Err error) ->
                                Err error

                            Nothing ->
                                Err "its video doesn't say how it is coded"

                Nothing ->
                    Err "its video doesn't say how it is coded"

        Nothing ->
            Err "its video has no pictures"


codecName : String -> String
codecName name =
    if List.member name [ "hvc1", "hev1", "dvh1", "dvhe" ] then
        "H.265 (HEVC)"

    else if name == "av01" then
        "AV1"

    else if name == "vp09" then
        "VP9"

    else if name == "mp4v" then
        "MPEG-4 Part 2"

    else if name == "encv" then
        "encrypted"

    else
        "\"" ++ name ++ "\""


{-| How far a track is to be turned, from the top left of its matrix: 0, 1 (90 degrees clockwise), 2 or 3.
-}
quarterTurns : Bytes -> Int
quarterTurns header =
    let
        matrix : Maybe ( Int, Int )
        matrix =
            Bytes.Decode.decode
                (u8
                    |> Bytes.Decode.andThen
                        (\version ->
                            skip
                                (if version == 1 then
                                    51

                                 else
                                    39
                                )
                                (Bytes.Decode.map2 (\a b -> ( signed a, signed b )) u32 u32)
                        )
                )
                header
    in
    case matrix of
        Just ( a, b ) ->
            if abs a >= abs b then
                if a < 0 then
                    2

                else
                    0

            else if b > 0 then
                1

            else
                3

        Nothing ->
            0


readColors : Bytes.Decode.Decoder (Maybe { bt709 : Bool, fullRange : Bool })
readColors =
    Bytes.Decode.string 4
        |> Bytes.Decode.andThen
            (\kind ->
                if kind == "nclx" then
                    skip 4 (Bytes.Decode.map2 (\matrix range -> colorsOf matrix (range >= 128)) u16 u8)

                else if kind == "nclc" then
                    skip 4 (Bytes.Decode.map (\matrix -> colorsOf matrix False) u16)

                else
                    Bytes.Decode.succeed Nothing
            )


{-| By the number that ISO 23001-8 has for how the colours are coded; 2 is "not said".
-}
colorsOf : Int -> Bool -> Maybe { bt709 : Bool, fullRange : Bool }
colorsOf matrix fullRange =
    if matrix == 1 then
        Just { bt709 = True, fullRange = fullRange }

    else if List.member matrix [ 4, 5, 6 ] then
        Just { bt709 = False, fullRange = fullRange }

    else
        Nothing


{-| H.264's description of itself (ISO 14496-15's AVCDecoderConfigurationRecord).
-}
readAvcConfig : Bytes.Decode.Decoder (Result String { parameterSets : Bytes, lengthSize : Int })
readAvcConfig =
    let
        parameterSet : Bytes.Decode.Decoder Bytes.Encode.Encoder
        parameterSet =
            u16
                |> Bytes.Decode.andThen Bytes.Decode.bytes
                |> Bytes.Decode.map (\set -> Bytes.Encode.sequence [ startCode, Bytes.Encode.bytes set ])

        sets : Int -> Bytes.Decode.Decoder (List Bytes.Encode.Encoder)
        sets count =
            Bytes.Decode.loop ( count, [] )
                (\( left, done ) ->
                    if left <= 0 then
                        Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse done))

                    else
                        Bytes.Decode.map (\set -> Bytes.Decode.Loop ( left - 1, set :: done )) parameterSet
                )
    in
    Bytes.Decode.map3
        (\profile lengths count -> ( profile, Bitwise.and 3 lengths + 1, Bitwise.and 31 count ))
        (skip 1 u8)
        (skip 2 u8)
        u8
        |> Bytes.Decode.andThen
            (\( profile, lengthSize, count ) ->
                Bytes.Decode.map2
                    (\sequences pictures ->
                        case profile of
                            110 ->
                                Err "its video has more than 8 bits a colour, which can't be played"

                            122 ->
                                Err "its video has more colours than usual (4:2:2), which can't be played"

                            244 ->
                                Err "its video has more colours than usual (4:4:4), which can't be played"

                            _ ->
                                Ok
                                    { parameterSets =
                                        Bytes.Encode.encode
                                            (Bytes.Encode.sequence (sequences ++ pictures))
                                    , lengthSize = lengthSize
                                    }
                    )
                    (sets count)
                    (u8 |> Bytes.Decode.andThen sets)
            )


startCode : Bytes.Encode.Encoder
startCode =
    Bytes.Encode.unsignedInt32 Bytes.BE 1


audioTrack : Int -> Bytes -> Result String AudioTrack
audioTrack movieTicks track =
    case
        Maybe.map2
            Tuple.pair
            (inside [ "mdia", "mdhd" ] track |> Maybe.andThen timeScale)
            (inside [ "mdia", "minf", "stbl" ] track)
    of
        Just ( ( trackTicks, length ), sampleTable ) ->
            case sampleEntry sampleTable of
                Just entry ->
                    if entry.name /= "mp4a" then
                        Err ("its sound is \"" ++ entry.name ++ "\", and only AAC can be played")

                    else
                        let
                            -- QuickTime has a second version of these fields with 16 more bytes, and the
                            -- description in a box of its own.
                            details : Bytes
                            details =
                                if Bytes.Decode.decode (skip 8 u16) entry.content == Just 1 then
                                    drop 44 entry.content

                                else
                                    drop 28 entry.content

                            description : Maybe Bytes
                            description =
                                case inside [ "esds" ] details of
                                    Just found ->
                                        Just found

                                    Nothing ->
                                        inside [ "wave", "esds" ] details
                        in
                        case description |> Maybe.andThen (Bytes.Decode.decode (skip 4 readDescription)) of
                            Just (Ok config) ->
                                let
                                    ( count, table ) =
                                        soundTable sampleTable

                                    start : Int
                                    start =
                                        editStart movieTicks trackTicks track
                                in
                                Ok
                                    { config = config
                                    , start = Duration.seconds (toFloat start / toFloat trackTicks)
                                    , duration = Duration.seconds (toFloat (length - start) / toFloat trackTicks)
                                    , sampleCount = count
                                    , table = LargeData.set table
                                    }

                            Just (Err error) ->
                                Err error

                            Nothing ->
                                Err "its sound doesn't say how it is coded"

                Nothing ->
                    Err "its sound doesn't say how it is coded"

        Nothing ->
            Err "its sound is empty"


{-| The decoder's part of a track's description (ISO 14496-1's ES\_Descriptor), which is descriptors
in descriptors, each a number for what it is, a length and its content.
-}
readDescription : Bytes.Decode.Decoder (Result String Bytes)
readDescription =
    let
        -- Seven bits in each byte, and whether more follow.
        length : Bytes.Decode.Decoder Int
        length =
            Bytes.Decode.loop 0
                (\sofar ->
                    Bytes.Decode.map
                        (\byte ->
                            if byte >= 128 then
                                Bytes.Decode.Loop (sofar * 128 + byte - 128)

                            else
                                Bytes.Decode.Done (sofar * 128 + byte)
                        )
                        u8
                )

        descriptor : Int -> (Int -> Bytes.Decode.Decoder a) -> Bytes.Decode.Decoder a
        descriptor tag content =
            u8
                |> Bytes.Decode.andThen
                    (\found ->
                        if found == tag then
                            length |> Bytes.Decode.andThen content

                        else
                            Bytes.Decode.fail
                    )

        -- Fields it may have, as its flags say.
        optional : Int -> Bytes.Decode.Decoder ()
        optional flags =
            Bytes.Decode.map (\_ -> ())
                (Bytes.Decode.bytes
                    ((if Bitwise.and 128 flags /= 0 then
                        2

                      else
                        0
                     )
                        + (if Bitwise.and 32 flags /= 0 then
                            2

                           else
                            0
                          )
                    )
                )
    in
    descriptor 3
        (\_ ->
            skip 2 u8
                |> Bytes.Decode.andThen optional
                |> Bytes.Decode.andThen
                    (\_ ->
                        descriptor 4
                            (\_ ->
                                u8
                                    |> Bytes.Decode.andThen
                                        (\kind ->
                                            if kind == 0x40 || kind == 0x67 then
                                                skip
                                                    12
                                                    (descriptor
                                                        5
                                                        (\size -> Bytes.Decode.map Ok (Bytes.Decode.bytes size))
                                                    )

                                            else
                                                Bytes.Decode.succeed
                                                    (Err "its sound isn't AAC, and only AAC can be played")
                                        )
                            )
                    )
        )



-- TABLES


{-| Goes through a track's samples, in the file's order, with where each is: `step` is given the sample's
number, offset and size.
-}
foldSamples : (Int -> Int -> Int -> a -> a) -> a -> Bytes -> ( Int, a )
foldSamples step initial sampleTable =
    let
        box : String -> FlatArray Int
        box name =
            inside [ name ] sampleTable |> Maybe.map numbers |> Maybe.withDefault FlatArray.empty

        -- The size of all samples if they have the same one, how many there are, and otherwise their sizes.
        sizes : FlatArray Int
        sizes =
            box "stsz"

        count : Int
        count =
            if get 1 sizes == 0 then
                min (get 2 sizes) (FlatArray.length sizes - 3)

            else
                get 2 sizes

        sizeOf : Int -> Int
        sizeOf index =
            if get 1 sizes == 0 then
                get (index + 3) sizes

            else
                get 1 sizes

        -- The samples are in chunks. Runs of chunks: the first one's number, from 1, and how many samples
        -- each has.
        runs : FlatArray Int
        runs =
            box "stsc"

        runCount : Int
        runCount =
            get 1 runs

        short : FlatArray Int
        short =
            box "stco"

        long : FlatArray Int
        long =
            box "co64"

        chunkCount : Int
        chunkCount =
            max (get 1 short) (get 1 long)

        chunkOffset : Int -> Int
        chunkOffset chunk =
            if FlatArray.isEmpty short then
                get (2 + 2 * chunk) long * 4294967296 + get (3 + 2 * chunk) long

            else
                get (2 + chunk) short

        go : { sample : Int, offset : Int, left : Int, chunk : Int, run : Int } -> a -> ( Int, a )
        go at done =
            if at.sample >= count then
                ( at.sample, done )

            else if at.left > 0 then
                let
                    size : Int
                    size =
                        sizeOf at.sample
                in
                go
                    { sample = at.sample + 1
                    , offset = at.offset + size
                    , left = at.left - 1
                    , chunk = at.chunk
                    , run = at.run
                    }
                    (step at.sample at.offset size done)

            else if at.chunk >= chunkCount then
                ( at.sample, done )

            else if at.run + 1 < runCount && get (2 + 3 * (at.run + 1)) runs <= at.chunk + 1 then
                go { at | run = at.run + 1 } done

            else
                go { at | offset = chunkOffset at.chunk, left = get (3 + 3 * at.run) runs, chunk = at.chunk + 1 } done
    in
    go { sample = 0, offset = 0, left = 0, chunk = 0, run = 0 } initial


{-| Rows of a table on their way to bytes: `block` of them become bytes at a time, as a list of all of a
long video's would take a lot of memory.
-}
type alias Rows =
    { rows : List Bytes.Encode.Encoder, count : Int, blocks : List Bytes.Encode.Encoder }


noRows : Rows
noRows =
    { rows = [], count = 0, blocks = [] }


addRow : Bytes.Encode.Encoder -> Rows -> Rows
addRow row rows =
    if rows.count >= 1024 then
        { rows = [ row ]
        , count = 1
        , blocks =
            Bytes.Encode.bytes (Bytes.Encode.encode (Bytes.Encode.sequence (List.reverse rows.rows)))
                :: rows.blocks
        }

    else
        { rows = row :: rows.rows, count = rows.count + 1, blocks = rows.blocks }


rowBytes : Rows -> Bytes
rowBytes rows =
    Bytes.Encode.encode
        (Bytes.Encode.sequence
            (List.reverse (List.reverse rows.rows |> Bytes.Encode.sequence |> (\last -> last :: rows.blocks)))
        )


soundTable : Bytes -> ( Int, Bytes )
soundTable sampleTable =
    foldSamples
        (\_ offset size rows -> addRow (Bytes.Encode.sequence [ encodeNumber offset, encodeNumber size ]) rows)
        noRows
        sampleTable
        |> Tuple.mapSecond rowBytes


encodeNumber : Int -> Bytes.Encode.Encoder
encodeNumber n =
    Bytes.Encode.unsignedInt32 Bytes.BE n


{-| A list of runs, each a number of samples and a value they have, and where in it a sample is.
-}
type alias Runs =
    { runs : FlatArray Int, at : Int, left : Int }


startRuns : FlatArray Int -> Runs
startRuns runs =
    { runs = runs, at = 0, left = get 2 runs }


{-| The value of the next sample, and the runs after it.
-}
nextRun : Runs -> Runs
nextRun state =
    if state.left > 0 || state.at + 1 >= get 1 state.runs then
        { runs = state.runs, at = state.at, left = state.left - 1 }

    else
        nextRun { runs = state.runs, at = state.at + 1, left = get (2 + 2 * (state.at + 1)) state.runs }


runValue : Runs -> Int
runValue state =
    get (3 + 2 * state.at) state.runs


pictureTable : { trackTicks : Int, start : Int } -> Bytes -> ( Int, Bytes )
pictureTable { trackTicks, start } sampleTable =
    let
        box : String -> FlatArray Int
        box name =
            inside [ name ] sampleTable |> Maybe.map numbers |> Maybe.withDefault FlatArray.empty

        -- The pictures that can be decoded on their own, counted from 1; all of them, if it isn't said.
        keys : FlatArray Int
        keys =
            box "stss"

        step :
            Int
            -> Int
            -> Int
            -> { rows : Rows, decodeAt : Int, lengths : Runs, delays : Runs, nextKey : Int, key : Int }
            -> { rows : Rows, decodeAt : Int, lengths : Runs, delays : Runs, nextKey : Int, key : Int }
        step sample offset size state =
            let
                isKey : Bool
                isKey =
                    FlatArray.isEmpty keys
                        || (state.nextKey <= get 1 keys && get (1 + state.nextKey) keys == sample + 1)

                key : Int
                key =
                    if isKey then
                        sample

                    else
                        state.key

                lengths : Runs
                lengths =
                    nextRun state.lengths

                delays : Runs
                delays =
                    nextRun state.delays

                -- They are decoded in another order than they are shown in.
                time : Int
                time =
                    state.decodeAt + signed (runValue delays) - start
            in
            { rows =
                addRow
                    (Bytes.Encode.sequence
                        [ encodeNumber offset
                        , encodeNumber size
                        , encodeNumber (max 0 (round (toFloat time * toFloat ticks / toFloat trackTicks)))
                        , encodeNumber key
                        ]
                    )
                    state.rows
            , decodeAt = state.decodeAt + runValue lengths
            , lengths = lengths
            , delays = delays
            , nextKey =
                if isKey then
                    state.nextKey + 1

                else
                    state.nextKey
            , key = key
            }
    in
    foldSamples step
        { rows = noRows
        , decodeAt = 0
        , lengths = startRuns (box "stts")
        , delays = startRuns (box "ctts")
        , nextKey = 1
        , key = 0
        }
        sampleTable
        |> Tuple.mapSecond (\state -> rowBytes state.rows)



-- FILES IN PIECES


{-| Where the pieces of a file in fragments are. `ticks` is how many a second has in its times, and `start` the time its
track starts at.
-}
type alias Pieces =
    { ticks : Int
    , start : Int
    , all : Array Piece
    }


{-| Where in the file a piece is, and from when to when it plays.
-}
type alias Piece =
    { offset : Int, size : Int, from : Duration, to : Duration }


{-| Reads the start of a file in fragments that has a video: up to the end of its index (the `sidx` box). The track has no
pictures of its own.
-}
videoInPieces : LargeData Bytes -> Result String ( VideoTrack, Pieces )
videoInPieces file =
    trackInPieces "vide" (videoTrack { inPieces = True }) file


{-| The same for one that has a sound. The times of its pieces of sound count from the start of the track, as `AudioTrack.start`
says how much of that to leave out.
-}
audioInPieces : LargeData Bytes -> Result String ( AudioTrack, Pieces )
audioInPieces file =
    trackInPieces "soun" audioTrack file |> Result.map (\( track, pieces ) -> ( track, { pieces | start = 0 } ))


trackInPieces : String -> (Int -> Bytes -> Result String track) -> LargeData Bytes -> Result String ( track, Pieces )
trackInPieces kind readTrack file =
    let
        ofKind : Bytes -> Maybe Bytes
        ofKind moov =
            boxes moov
                |> List.filter (\box -> box.name == "trak" && trackKind box.content == Just kind)
                |> List.head
                |> Maybe.map .content
    in
    case
        ( fileBox "moov" 0 file |> Maybe.andThen (\moov -> Maybe.map (Tuple.pair moov) (ofKind moov))
        , piecesOf file
        )
    of
        ( Just ( moov, track ), Just all ) ->
            let
                movieTicks : Int
                movieTicks =
                    inside [ "mvhd" ] moov |> Maybe.andThen timeScale |> Maybe.map Tuple.first |> Maybe.withDefault 1000

                trackTicks : Int
                trackTicks =
                    inside [ "mdia", "mdhd" ] track
                        |> Maybe.andThen timeScale
                        |> Maybe.map Tuple.first
                        |> Maybe.withDefault 1000
            in
            readTrack movieTicks track
                |> Result.map
                    (\found ->
                        ( found
                        , { ticks = trackTicks
                          , start = editStart movieTicks trackTicks track
                          , all = Array.fromList all
                          }
                        )
                    )

        _ ->
            Err "it isn't an MP4 file in fragments with an index"


{-| What a file's index (its first `sidx` box) lists.
-}
piecesOf : LargeData Bytes -> Maybe (List Piece)
piecesOf file =
    let
        -- Where the first `sidx` box ends, and its content.
        find : Int -> List Box -> Maybe ( Int, Bytes )
        find pos list =
            case list of
                box :: rest ->
                    let
                        end : Int
                        end =
                            pos + 8 + Bytes.width box.content
                    in
                    if box.name == "sidx" then
                        Just ( end, box.content )

                    else
                        find end rest

                [] ->
                    Nothing
    in
    find 0 (boxes (LargeData.get file))
        |> Maybe.andThen (\( end, content ) -> Bytes.Decode.decode (readIndex end) content)


{-| An index, given where it ends in the file: places in it are counted from there.
-}
readIndex : Int -> Bytes.Decode.Decoder (List Piece)
readIndex end =
    u8
        |> Bytes.Decode.andThen
            (\version ->
                let
                    time : Bytes.Decode.Decoder Int
                    time =
                        if version == 0 then
                            u32

                        else
                            u64
                in
                skip
                    7
                    (Bytes.Decode.map4
                        (\perSecond from offset count -> ( max 1 perSecond, from, ( offset, count ) ))
                        u32
                        time
                        time
                        u32
                    )
            )
        |> Bytes.Decode.andThen
            (\( perSecond, first, ( offset, count ) ) ->
                Bytes.Decode.loop
                    { left = modBy 65536 count, time = first, offset = end + offset, done = [] }
                    (\at ->
                        if at.left <= 0 then
                            Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse at.done))

                        else
                            Bytes.Decode.map3
                                (\sized length _ ->
                                    if sized >= 2147483648 then
                                        -- An index of indexes, which isn't followed.
                                        Bytes.Decode.Done []

                                    else
                                        Bytes.Decode.Loop
                                            { left = at.left - 1
                                            , time = at.time + length
                                            , offset = at.offset + sized
                                            , done =
                                                { offset = at.offset
                                                , size = sized
                                                , from = Duration.seconds (toFloat at.time / toFloat perSecond)
                                                , to = Duration.seconds (toFloat (at.time + length) / toFloat perSecond)
                                                }
                                                    :: at.done
                                            }
                                )
                                u32
                                u32
                                u32
                    )
            )


{-| How long the file plays for, by its index: the rest of its start doesn't always say.
-}
lengthOf : Pieces -> Duration
lengthOf pieces =
    Array.get (Array.length pieces.all - 1) pieces.all |> Maybe.map .to |> Maybe.withDefault (Duration.seconds 0)


{-| The number of the piece that plays at a moment (the last one, after the end).
-}
pieceAt : Duration -> Pieces -> Int
pieceAt time pieces =
    Array.foldl
        (\piece ( number, found ) ->
            ( number + 1
            , if Duration.inMilliseconds piece.from <= Duration.inMilliseconds time then
                number

              else
                found
            )
        )
        ( 0, 0 )
        pieces.all
        |> Tuple.second


{-| Up to when it can be played from a moment on without a stop, given which pieces are there.
-}
readyUntil : Duration -> Pieces -> (Int -> Bool) -> Duration
readyUntil time pieces isThere =
    let
        go : Int -> Duration -> Duration
        go number ready =
            case Array.get number pieces.all of
                Just piece ->
                    if isThere number then
                        go (number + 1) piece.to

                    else
                        ready

                Nothing ->
                    ready
    in
    go (pieceAt time pieces) time


{-| The pictures (or pieces of sound) in one piece of a file, in the order they are to be decoded in. Places are in the
piece, not in the file, and `key`s are counted from its first.
-}
picturesIn : Pieces -> Bytes -> Array Picture
picturesIn pieces bytes =
    let
        go : Int -> List Box -> List Picture -> List Picture
        go pos list done =
            case list of
                box :: rest ->
                    go (pos + 8 + Bytes.width box.content)
                        rest
                        (if box.name == "moof" then
                            boxes box.content
                                |> List.filter (\inner -> inner.name == "traf")
                                |> List.head
                                |> Maybe.map (\traf -> fragmentPictures pieces pos traf.content done)
                                |> Maybe.withDefault done

                         else
                            done
                        )

                [] ->
                    done
    in
    go 0 (boxes bytes) [] |> List.reverse |> Array.fromList


{-| Adds the pictures of a fragment, whose description starts at `pos`, to those before it (the last one first).
-}
fragmentPictures : Pieces -> Int -> Bytes -> List Picture -> List Picture
fragmentPictures pieces pos traf before =
    let
        optional : Bool -> Int -> Bytes.Decode.Decoder Int -> Bytes.Decode.Decoder Int
        optional isThere default decoder =
            if isThere then
                decoder

            else
                Bytes.Decode.succeed default

        has : Int -> Int -> Bool
        has flag flags =
            Bitwise.and flag flags /= 0

        defaults : { length : Int, size : Int, flags : Int }
        defaults =
            inside [ "tfhd" ] traf
                |> Maybe.andThen
                    (Bytes.Decode.decode
                        (u32
                            |> Bytes.Decode.andThen
                                (\flags ->
                                    skip
                                        (4
                                            + (if has 1 flags then
                                                8

                                               else
                                                0
                                              )
                                            + (if has 2 flags then
                                                4

                                               else
                                                0
                                              )
                                        )
                                        (Bytes.Decode.map3
                                            (\length size sampleFlags ->
                                                { length = length, size = size, flags = sampleFlags }
                                            )
                                            (optional (has 8 flags) 0 u32)
                                            (optional (has 16 flags) 0 u32)
                                            (optional (has 32 flags) 0 u32)
                                        )
                                )
                        )
                    )
                |> Maybe.withDefault { length = 0, size = 0, flags = 0 }

        decodeAt : Int
        decodeAt =
            inside [ "tfdt" ] traf
                |> Maybe.andThen
                    (Bytes.Decode.decode
                        (u32
                            |> Bytes.Decode.andThen
                                (\version ->
                                    if version >= 16777216 then
                                        u64

                                    else
                                        u32
                                )
                        )
                    )
                |> Maybe.withDefault 0

        run : ( Int, List Picture ) -> Bytes.Decode.Decoder ( Int, List Picture )
        run ( time, done ) =
            Bytes.Decode.map2 Tuple.pair u32 u32
                |> Bytes.Decode.andThen
                    (\( flags, count ) ->
                        Bytes.Decode.map2 Tuple.pair
                            (optional (has 1 flags) 0 u32)
                            (optional (has 4 flags) defaults.flags u32)
                            |> Bytes.Decode.andThen
                                (\( offset, firstFlags ) ->
                                    Bytes.Decode.loop
                                        { left = count
                                        , offset = pos + signed offset
                                        , time = time
                                        , done = done
                                        , number = List.length done
                                        }
                                        (\at ->
                                            if at.left <= 0 then
                                                Bytes.Decode.succeed (Bytes.Decode.Done ( at.time, at.done ))

                                            else
                                                Bytes.Decode.map4
                                                    (\length size sampleFlags delay ->
                                                        Bytes.Decode.Loop
                                                            { left = at.left - 1
                                                            , offset = at.offset + size
                                                            , time = at.time + length
                                                            , number = at.number + 1
                                                            , done =
                                                                { offset = at.offset
                                                                , size = size
                                                                , time =
                                                                    Duration.milliseconds
                                                                        (max
                                                                            0
                                                                            (toFloat
                                                                                (at.time + signed delay - pieces.start)
                                                                                * 1000
                                                                                / toFloat pieces.ticks
                                                                            )
                                                                        )
                                                                , key =
                                                                    -- The flag says that it isn't one.
                                                                    if has 65536 sampleFlags then
                                                                        List.head at.done
                                                                            |> Maybe.map .key
                                                                            |> Maybe.withDefault 0

                                                                    else
                                                                        at.number
                                                                }
                                                                    :: at.done
                                                            }
                                                    )
                                                    (optional (has 256 flags) defaults.length u32)
                                                    (optional (has 512 flags) defaults.size u32)
                                                    (optional (has 1024 flags)
                                                        (if at.left == count then
                                                            firstFlags

                                                         else
                                                            defaults.flags
                                                        )
                                                        u32
                                                    )
                                                    (optional (has 2048 flags) 0 u32)
                                        )
                                )
                    )
    in
    boxes traf
        |> List.filter (\box -> box.name == "trun")
        |> List.foldl
            (\box state -> Bytes.Decode.decode (run state) box.content |> Maybe.withDefault state)
            ( decodeAt, before )
        |> Tuple.second
