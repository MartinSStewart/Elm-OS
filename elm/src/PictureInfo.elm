module PictureInfo exposing (Format(..), Info, Location, Orientation(..), orientation, read)

{-| What a picture file says about itself besides its pixels: its size, and what the camera or
program that made it wrote down (when, where, with what). From a JPEG's Exif segment
(<https://www.cipa.jp/std/documents/download_e.html?DC-008-Translation-2023-E>), a TIFF file in
miniature, a PNG's `eXIf` and text chunks (<https://www.w3.org/TR/png-3/#11textinfo>), and a
WebP's `EXIF` chunk (<https://www.rfc-editor.org/rfc/rfc9649>).

The files come from anywhere, so nothing in them is trusted: a value that is missing, points
outside the file or makes no sense is left out.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Dict exposing (Dict)
import Duration exposing (Duration)
import Length exposing (Length)


type Format
    = Jpeg
    | Png
    | WebP


{-| `width` and `height` are the file's own, in pixels, turned upright (see `Orientation`).
`taken` is the camera's clock, whatever time zone it was set to, like "2024-05-01 14:03:22".
-}
type alias Info =
    { format : Format
    , width : Int
    , height : Int
    , title : Maybe String
    , description : Maybe String
    , author : Maybe String
    , copyright : Maybe String
    , taken : Maybe String
    , camera : Maybe String
    , lens : Maybe String
    , software : Maybe String
    , exposure : Maybe Duration
    , fNumber : Maybe Float
    , iso : Maybe Int
    , focalLength : Maybe Length
    , location : Maybe Location
    }


{-| Where a picture was taken, in degrees: north and east are positive.
-}
type alias Location =
    { lat : Float
    , lon : Float
    , altitude : Maybe Length
    }


{-| How the pixels in the file have to be turned to stand upright: a camera held on its side
writes them as its sensor has them, and says which way it was held. The names are Exif's: where
the first row of pixels is, and then the first column.
-}
type Orientation
    = TopLeft
    | TopRight
    | BottomRight
    | BottomLeft
    | LeftTop
    | RightTop
    | RightBottom
    | LeftBottom


{-| What a JPEG, PNG or WebP file says. Nothing if it is none of them.
-}
read : Bytes -> Maybe Info
read file =
    parts file
        |> Maybe.map
            (\found ->
                let
                    tags : Tags
                    tags =
                        Maybe.map readTags found.exif |> Maybe.withDefault noTags

                    ( width, height ) =
                        if swapsSides (orientationOf tags) then
                            ( found.height, found.width )

                        else
                            ( found.width, found.height )

                    written : List String -> Maybe String
                    written names =
                        List.filterMap (\name -> Dict.get name found.texts) names |> List.head
                in
                { format = found.format
                , width = width
                , height = height
                , title = written [ "Title" ]
                , description = firstOf [ textTag 0x010E tags.main, written [ "Description", "Comment" ] ]
                , author = firstOf [ textTag 0x013B tags.main, written [ "Author" ] ]
                , copyright = firstOf [ textTag 0x8298 tags.main, written [ "Copyright" ] ]
                , taken =
                    firstOf
                        [ textTag 0x9003 tags.camera |> Maybe.andThen dateTime
                        , textTag 0x0132 tags.main |> Maybe.andThen dateTime
                        , written [ "Creation Time" ]
                        ]
                , camera = camera (textTag 0x010F tags.main) (textTag 0x0110 tags.main)
                , lens = textTag 0xA434 tags.camera
                , software = firstOf [ textTag 0x0131 tags.main, written [ "Software" ] ]
                , exposure = positiveTag 0x829A tags.camera |> Maybe.map Duration.seconds
                , fNumber = positiveTag 0x829D tags.camera
                , iso = positiveTag 0x8827 tags.camera |> Maybe.map round
                , focalLength = positiveTag 0x920A tags.camera |> Maybe.map Length.millimeters
                , location = location tags.gps
                }
            )


{-| Which way up a picture file's pixels are.
-}
orientation : Bytes -> Orientation
orientation file =
    parts file
        |> Maybe.andThen .exif
        |> Maybe.map (\exif -> orientationOf (readTags exif))
        |> Maybe.withDefault TopLeft


firstOf : List (Maybe a) -> Maybe a
firstOf options =
    List.filterMap identity options |> List.head


{-| "2024:05:01 14:03:22", as Exif writes a time, the usual way. A camera whose clock was never
set writes zeros or spaces.
-}
dateTime : String -> Maybe String
dateTime text =
    case String.split " " text of
        [ date, time ] ->
            case List.map String.toInt (String.split ":" date) of
                [ Just year, Just month, Just day ] ->
                    if year > 0 && month > 0 && day > 0 then
                        Just (String.replace ":" "-" date ++ " " ++ time)

                    else
                        Nothing

                _ ->
                    Nothing

        _ ->
            Nothing


{-| Most makers start the model's name with their own.
-}
camera : Maybe String -> Maybe String -> Maybe String
camera maybeMaker maybeModel =
    case maybeModel of
        Just model ->
            case maybeMaker of
                Just maker ->
                    if String.startsWith (String.toLower (firstWord maker)) (String.toLower model) then
                        Just model

                    else
                        Just (maker ++ " " ++ model)

                Nothing ->
                    Just model

        Nothing ->
            maybeMaker


firstWord : String -> String
firstWord text =
    String.words text |> List.head |> Maybe.withDefault text


location : Directory -> Maybe Location
location gps =
    let
        coordinate : Int -> Int -> String -> Float -> Maybe Float
        coordinate valueTag sideTag negativeSide limit =
            case Dict.get valueTag gps of
                Just (Numbers [ degrees, minutes, seconds ]) ->
                    let
                        size : Float
                        size =
                            degrees + minutes / 60 + seconds / 3600
                    in
                    if size >= 0 && size <= limit then
                        if textTag sideTag gps == Just negativeSide then
                            Just -size

                        else
                            Just size

                    else
                        Nothing

                _ ->
                    Nothing

        altitude : Maybe Length
        altitude =
            numberTag 6 gps
                |> Maybe.map
                    (\metres ->
                        if numberTag 5 gps == Just 1 then
                            -- Below sea level.
                            Length.meters -metres

                        else
                            Length.meters metres
                    )
    in
    case ( coordinate 2 1 "S" 90, coordinate 4 3 "W" 180 ) of
        ( Just lat, Just lon ) ->
            if lat == 0 && lon == 0 then
                -- What some cameras write before they know where they are.
                Nothing

            else
                Just { lat = lat, lon = lon, altitude = altitude }

        _ ->
            Nothing


orientationOf : Tags -> Orientation
orientationOf tags =
    case Maybe.map round (numberTag 0x0112 tags.main) of
        Just 2 ->
            TopRight

        Just 3 ->
            BottomRight

        Just 4 ->
            BottomLeft

        Just 5 ->
            LeftTop

        Just 6 ->
            RightTop

        Just 7 ->
            RightBottom

        Just 8 ->
            LeftBottom

        _ ->
            TopLeft


swapsSides : Orientation -> Bool
swapsSides turned =
    case turned of
        TopLeft ->
            False

        TopRight ->
            False

        BottomRight ->
            False

        BottomLeft ->
            False

        LeftTop ->
            True

        RightTop ->
            True

        RightBottom ->
            True

        LeftBottom ->
            True



-- FILES


{-| The parts of a file this reads: `exif` is the TIFF file inside, and `texts` a PNG's texts
by their keywords.
-}
type alias Parts =
    { format : Format
    , width : Int
    , height : Int
    , exif : Maybe Bytes
    , texts : Dict String String
    }


parts : Bytes -> Maybe Parts
parts file =
    case readAt 0 (Bytes.Decode.unsignedInt16 Bytes.BE) file of
        Just 0xFFD8 ->
            segments file 2 { format = Jpeg, width = 0, height = 0, exif = Nothing, texts = Dict.empty }

        Just 0x8950 ->
            Bytes.Decode.decode
                (Bytes.Decode.bytes 8
                    |> Bytes.Decode.andThen
                        (\_ ->
                            chunks
                                (Bytes.width file - 8)
                                { format = Png, width = 0, height = 0, exif = Nothing, texts = Dict.empty }
                        )
                )
                file

        -- "RI" of "RIFF", which other kinds of files start with too.
        Just 0x5249 ->
            if readAt 8 (Bytes.Decode.unsignedInt32 Bytes.BE) file == Just 0x57454250 then
                Just (webpChunks file 12 { format = WebP, width = 0, height = 0, exif = Nothing, texts = Dict.empty })

            else
                Nothing

        _ ->
            Nothing


{-| A JPEG's segments from `at` up to the pixels: the size is in the frame header, and Exif in
the first APP1 segment that says so (others hold XMP).
-}
segments : Bytes -> Int -> Parts -> Maybe Parts
segments file at found =
    if at >= Bytes.width file then
        Just found

    else
        case
            readAt
                at
                (Bytes.Decode.map2
                    Tuple.pair
                    (Bytes.Decode.unsignedInt16 Bytes.BE)
                    (Bytes.Decode.unsignedInt16 Bytes.BE)
                )
                file
        of
            Just ( marker, length ) ->
                if marker == 0xFFFF then
                    -- Fill bytes.
                    segments file (at + 1) found

                else if marker < 0xFF00 || marker == 0xFFDA || marker == 0xFFD9 || length < 2 then
                    Just found

                else if marker == 0xFFE1 && found.exif == Nothing then
                    segments file (at + 2 + length) { found | exif = exifSegment (at + 4) (length - 2) file }

                else if
                    marker
                        >= 0xFFC0
                        && marker
                        <= 0xFFCF
                        && marker
                        /= 0xFFC4
                        && marker
                        /= 0xFFC8
                        && marker
                        /= 0xFFCC
                then
                    -- The bits a sample has come before the size.
                    case
                        readAt
                            (at + 5)
                            (Bytes.Decode.map2
                                Tuple.pair
                                (Bytes.Decode.unsignedInt16 Bytes.BE)
                                (Bytes.Decode.unsignedInt16 Bytes.BE)
                            )
                            file
                    of
                        Just ( height, width ) ->
                            segments file (at + 2 + length) { found | width = width, height = height }

                        Nothing ->
                            Just found

                else
                    segments file (at + 2 + length) found

            Nothing ->
                Just found


exifSegment : Int -> Int -> Bytes -> Maybe Bytes
exifSegment at length file =
    -- "Exif" and two zeros.
    if length > 6 && readAt at (Bytes.Decode.unsignedInt32 Bytes.BE) file == Just 0x45786966 then
        readAt (at + 6) (Bytes.Decode.bytes (length - 6)) file

    else
        Nothing


{-| A WebP's chunks from `at` on. The first that says a size has the picture's.
-}
webpChunks : Bytes -> Int -> Parts -> Parts
webpChunks file at found =
    if at >= Bytes.width file then
        found

    else
        case
            readAt
                at
                (Bytes.Decode.map2
                    Tuple.pair
                    (Bytes.Decode.unsignedInt32 Bytes.BE)
                    (Bytes.Decode.unsignedInt32 Bytes.LE)
                )
                file
        of
            Just ( kind, length ) ->
                let
                    sized : Bytes.Decode.Decoder ( Int, Int ) -> Int -> Parts
                    sized decoder from =
                        if found.width > 0 then
                            found

                        else
                            case readAt (at + 8 + from) decoder file of
                                Just ( width, height ) ->
                                    { found | width = width, height = height }

                                Nothing ->
                                    found

                    twoBytes : Bytes.Decode.Decoder Int
                    twoBytes =
                        Bytes.Decode.unsignedInt16 Bytes.LE

                    threeBytes : Bytes.Decode.Decoder Int
                    threeBytes =
                        Bytes.Decode.map2 (\low high -> low + 65536 * high) twoBytes Bytes.Decode.unsignedInt8
                in
                webpChunks file
                    (at + 8 + max 0 length + modBy 2 length)
                    (case kind of
                        -- VP8X
                        0x56503858 ->
                            sized
                                (Bytes.Decode.map2 (\width height -> ( width + 1, height + 1 )) threeBytes threeBytes)
                                4

                        -- VP8 and a space: 14 bits each, and two for a scale nothing uses.
                        0x56503820 ->
                            sized
                                (Bytes.Decode.map2
                                    (\width height -> ( modBy 16384 width, modBy 16384 height ))
                                    twoBytes
                                    twoBytes
                                )
                                6

                        -- VP8L: 14 bits each, one after the other.
                        0x5650384C ->
                            sized
                                (Bytes.Decode.map
                                    (\sizes -> ( modBy 16384 sizes + 1, modBy 16384 (sizes // 16384) + 1 ))
                                    (Bytes.Decode.unsignedInt32 Bytes.LE)
                                )
                                1

                        -- EXIF: the TIFF file, which some programs put a JPEG segment's start before.
                        0x45584946 ->
                            case exifSegment (at + 8) length file of
                                Just exif ->
                                    { found | exif = Just exif }

                                Nothing ->
                                    { found | exif = readAt (at + 8) (Bytes.Decode.bytes length) file }

                        _ ->
                            found
                    )

            Nothing ->
                found


{-| A PNG's chunks, with this many bytes left of the file.
-}
chunks : Int -> Parts -> Bytes.Decode.Decoder Parts
chunks fileLeft start =
    Bytes.Decode.loop ( fileLeft, start )
        (\( left, found ) ->
            if left < 12 then
                Bytes.Decode.succeed (Bytes.Decode.Done found)

            else
                Bytes.Decode.map2 Tuple.pair (Bytes.Decode.unsignedInt32 Bytes.BE) (Bytes.Decode.unsignedInt32 Bytes.BE)
                    |> Bytes.Decode.andThen
                        (\( length, kind ) ->
                            if length > left - 12 then
                                Bytes.Decode.succeed (Bytes.Decode.Done found)

                            else
                                Bytes.Decode.map2
                                    (\data _ -> Bytes.Decode.Loop ( left - 12 - length, chunk kind data found ))
                                    (Bytes.Decode.bytes length)
                                    (Bytes.Decode.unsignedInt32 Bytes.BE)
                        )
        )


chunk : Int -> Bytes -> Parts -> Parts
chunk kind data found =
    case kind of
        -- IHDR
        0x49484452 ->
            case
                readAt
                    0
                    (Bytes.Decode.map2
                        Tuple.pair
                        (Bytes.Decode.unsignedInt32 Bytes.BE)
                        (Bytes.Decode.unsignedInt32 Bytes.BE)
                    )
                    data
            of
                Just ( width, height ) ->
                    { found | width = width, height = height }

                Nothing ->
                    found

        -- eXIf
        0x65584966 ->
            { found | exif = Just data }

        -- tEXt: the keyword, a zero, and the text in Latin-1.
        0x74455874 ->
            case splitAtZero (byteList (min maxText (Bytes.width data)) data) of
                Just ( keyword, text ) ->
                    addText (latin1 keyword) (latin1 text) found

                Nothing ->
                    found

        -- iTXt: the keyword, a zero, whether it is compressed (those are left out) and how, the
        -- language, a zero, the keyword in it, a zero, and the text in UTF-8.
        0x69545874 ->
            case splitAtZero (byteList (min maxText (Bytes.width data)) data) of
                Just ( keyword, 0 :: _ :: rest ) ->
                    case splitAtZero rest |> Maybe.andThen (\( _, afterLanguage ) -> splitAtZero afterLanguage) of
                        Just ( _, text ) ->
                            case
                                readAt
                                    (Bytes.width data - List.length text)
                                    (Bytes.Decode.string (List.length text))
                                    data
                            of
                                Just string ->
                                    addText (latin1 keyword) string found

                                Nothing ->
                                    found

                        Nothing ->
                            found

                _ ->
                    found

        _ ->
            found


{-| Longer texts than this many bytes aren't worth reading (some programs keep all their settings
in one).
-}
maxText : Int
maxText =
    10000


addText : String -> String -> Parts -> Parts
addText keyword text found =
    case clean text of
        Just string ->
            { found | texts = Dict.insert keyword string found.texts }

        Nothing ->
            found


splitAtZero : List Int -> Maybe ( List Int, List Int )
splitAtZero bytes =
    splitAtZeroHelper [] bytes


splitAtZeroHelper : List Int -> List Int -> Maybe ( List Int, List Int )
splitAtZeroHelper before bytes =
    case bytes of
        0 :: after ->
            Just ( List.reverse before, after )

        byte :: rest ->
            splitAtZeroHelper (byte :: before) rest

        [] ->
            Nothing


latin1 : List Int -> String
latin1 bytes =
    String.fromList (List.map Char.fromCode bytes)


{-| Text on one line, without what can't be shown. Nothing if that is all there is.
-}
clean : String -> Maybe String
clean text =
    let
        words : String
        words =
            String.map
                (\char ->
                    if Char.toCode char < 32 || Char.toCode char == 127 then
                        ' '

                    else
                        char
                )
                text
                |> String.words
                |> String.join " "
    in
    if words == "" then
        Nothing

    else
        Just words


byteList : Int -> Bytes -> List Int
byteList count bytes =
    Bytes.Decode.decode
        (Bytes.Decode.loop ( count, [] )
            (\( left, done ) ->
                if left <= 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse done))

                else
                    Bytes.Decode.map (\byte -> Bytes.Decode.Loop ( left - 1, byte :: done )) Bytes.Decode.unsignedInt8
            )
        )
        bytes
        |> Maybe.withDefault []


readAt : Int -> Bytes.Decode.Decoder a -> Bytes -> Maybe a
readAt at decoder bytes =
    if at < 0 || at > Bytes.width bytes then
        Nothing

    else
        Bytes.Decode.decode (Bytes.Decode.bytes at |> Bytes.Decode.andThen (\_ -> decoder)) bytes



-- TIFF


{-| The three lists of tags that hold what `Info` has: about the picture, the camera's settings,
and where it was.
-}
type alias Tags =
    { main : Directory
    , camera : Directory
    , gps : Directory
    }


type alias Directory =
    Dict Int Value


type Value
    = Text String
    | Numbers (List Float)


noTags : Tags
noTags =
    { main = Dict.empty, camera = Dict.empty, gps = Dict.empty }


readTags : Bytes -> Tags
readTags tiff =
    let
        endian : Maybe Bytes.Endianness
        endian =
            case readAt 0 (Bytes.Decode.unsignedInt16 Bytes.BE) tiff of
                -- "II"
                Just 0x4949 ->
                    Just Bytes.LE

                -- "MM"
                Just 0x4D4D ->
                    Just Bytes.BE

                _ ->
                    Nothing
    in
    case endian of
        Just order ->
            let
                main_ : Directory
                main_ =
                    readAt 4 (Bytes.Decode.unsignedInt32 order) tiff
                        |> Maybe.map (directory order tiff)
                        |> Maybe.withDefault Dict.empty

                pointedTo : Int -> Directory
                pointedTo tag =
                    numberTag tag main_
                        |> Maybe.map (\at -> directory order tiff (round at))
                        |> Maybe.withDefault Dict.empty
            in
            { main = main_, camera = pointedTo 0x8769, gps = pointedTo 0x8825 }

        Nothing ->
            noTags


{-| The tags listed at this place: how many there are, and 12 bytes for each.
-}
directory : Bytes.Endianness -> Bytes -> Int -> Directory
directory order tiff at =
    case readAt at (Bytes.Decode.unsignedInt16 order) tiff of
        Just count ->
            List.range 0 (min count 300 - 1)
                |> List.filterMap (\index -> entry order tiff (at + 2 + index * 12))
                |> Dict.fromList

        Nothing ->
            Dict.empty


{-| A tag and its value: what kind it is, how many there are, and the value, or where it is if it
is longer than 4 bytes.
-}
entry : Bytes.Endianness -> Bytes -> Int -> Maybe ( Int, Value )
entry order tiff at =
    readAt at
        (Bytes.Decode.map3 (\tag kind count -> { tag = tag, kind = kind, count = count })
            (Bytes.Decode.unsignedInt16 order)
            (Bytes.Decode.unsignedInt16 order)
            (Bytes.Decode.unsignedInt32 order)
        )
        tiff
        |> Maybe.andThen
            (\{ tag, kind, count } ->
                let
                    valueAt : Int -> Maybe Int
                    valueAt width =
                        if width <= 4 then
                            Just (at + 8)

                        else
                            readAt (at + 8) (Bytes.Decode.unsignedInt32 order) tiff

                    numbers : Int -> Bytes.Decode.Decoder Float -> Maybe ( Int, Value )
                    numbers width decoder =
                        if count < 1 || count > 16 then
                            -- None of the ones read here.
                            Nothing

                        else
                            valueAt (width * count)
                                |> Maybe.andThen (\start -> readAt start (several count decoder) tiff)
                                |> Maybe.map (\values -> ( tag, Numbers values ))
                in
                case kind of
                    1 ->
                        numbers 1 (Bytes.Decode.map toFloat Bytes.Decode.unsignedInt8)

                    2 ->
                        if count < 1 || count > maxText then
                            Nothing

                        else
                            valueAt count
                                |> Maybe.andThen (\start -> readAt start (Bytes.Decode.bytes count) tiff)
                                |> Maybe.andThen textUpToZero
                                |> Maybe.map (\string -> ( tag, Text string ))

                    3 ->
                        numbers 2 (Bytes.Decode.map toFloat (Bytes.Decode.unsignedInt16 order))

                    4 ->
                        numbers 4 (Bytes.Decode.map toFloat (Bytes.Decode.unsignedInt32 order))

                    5 ->
                        numbers 8
                            (Bytes.Decode.map2 (\top bottom -> toFloat top / toFloat bottom)
                                (Bytes.Decode.unsignedInt32 order)
                                (Bytes.Decode.unsignedInt32 order)
                            )

                    _ ->
                        Nothing
            )


several : Int -> Bytes.Decode.Decoder a -> Bytes.Decode.Decoder (List a)
several count decoder =
    Bytes.Decode.loop ( count, [] )
        (\( left, done ) ->
            if left <= 0 then
                Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse done))

            else
                Bytes.Decode.map (\value -> Bytes.Decode.Loop ( left - 1, value :: done )) decoder
        )


{-| Exif says its text is ASCII, but UTF-8 is common, and Latin-1 where it isn't that.
-}
textUpToZero : Bytes -> Maybe String
textUpToZero bytes =
    let
        all : List Int
        all =
            byteList (Bytes.width bytes) bytes

        text : List Int
        text =
            splitAtZero all |> Maybe.map Tuple.first |> Maybe.withDefault all
    in
    Bytes.Decode.decode (Bytes.Decode.string (List.length text)) bytes
        |> Maybe.withDefault (latin1 text)
        |> clean


textTag : Int -> Directory -> Maybe String
textTag tag tags =
    case Dict.get tag tags of
        Just (Text text) ->
            Just text

        Just (Numbers _) ->
            Nothing

        Nothing ->
            Nothing


{-| A tag's number, or the first of them. A fraction with 0 below the line isn't one.
-}
numberTag : Int -> Directory -> Maybe Float
numberTag tag tags =
    case Dict.get tag tags of
        Just (Numbers (number :: _)) ->
            if isNaN number || isInfinite number then
                Nothing

            else
                Just number

        Just (Numbers []) ->
            Nothing

        Just (Text _) ->
            Nothing

        Nothing ->
            Nothing


positiveTag : Int -> Directory -> Maybe Float
positiveTag tag tags =
    numberTag tag tags
        |> Maybe.andThen
            (\number ->
                if number > 0 then
                    Just number

                else
                    Nothing
            )
