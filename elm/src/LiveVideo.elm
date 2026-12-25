module LiveVideo exposing (LiveVideo, addPicture, init, latest, number, picturesFrom, size, start)

{-| A video that is being filmed: compressed pictures as they come from someone in a call. The newest is the one to
show, as soon as it is there, so a picture's time is only its number.

Keeps the pictures from the last one that can be decoded on its own, which is where a decoder has to start.

-}

import Bits
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import FlatArray exposing (FlatArray)


type LiveVideo
    = LiveVideo
        { -- Which one it is, of all there have been
          number : Int
        , -- The number of the picture to come
          count : Int
        , size : { width : Int, height : Int }
        , -- The newest first
          pictures : List { number : Int, data : Bytes }
        }


{-| One without pictures yet. `number` must be another one for each.
-}
init : Int -> LiveVideo
init newNumber =
    LiveVideo { number = newNumber, count = 0, size = { width = 0, height = 0 }, pictures = [] }


number : LiveVideo -> Int
number (LiveVideo video) =
    video.number


{-| Its width and height, once a picture that can be decoded on its own has come. Until then it can't be shown.
-}
size : LiveVideo -> Maybe { width : Int, height : Int }
size (LiveVideo video) =
    if List.isEmpty video.pictures then
        Nothing

    else
        Just video.size


{-| The number of the newest picture.
-}
latest : LiveVideo -> Int
latest (LiveVideo video) =
    video.count - 1


{-| The number of the picture that decoding has to start at.
-}
start : LiveVideo -> Int
start (LiveVideo video) =
    video.count - List.length video.pictures


{-| The pictures from this number on that are still there, in the order they came in.
-}
picturesFrom : Int -> LiveVideo -> List { number : Int, data : Bytes }
picturesFrom first (LiveVideo video) =
    List.filter (\picture -> picture.number >= first) video.pictures |> List.reverse


{-| The next picture: a VP8 frame, or H.264 with start codes.
-}
addPicture : Bytes -> LiveVideo -> LiveVideo
addPicture data (LiveVideo video) =
    let
        picture : { number : Int, data : Bytes }
        picture =
            { number = video.count, data = data }
    in
    case keyPictureSize data of
        Just newSize ->
            LiveVideo { video | count = video.count + 1, size = newSize, pictures = [ picture ] }

        Nothing ->
            if List.isEmpty video.pictures then
                -- It changes one that didn't come.
                LiveVideo video

            else
                LiveVideo { video | count = video.count + 1, pictures = picture :: video.pictures }


{-| The size of a picture that can be decoded on its own. Nothing for the others.
-}
keyPictureSize : Bytes -> Maybe { width : Int, height : Int }
keyPictureSize data =
    case firstBytes data of
        -- H.264: a sequence parameter set (a unit of kind 7) is in front, maybe after a delimiter (kind 9).
        0 :: 0 :: 0 :: 1 :: 9 :: _ :: 0 :: 0 :: 0 :: 1 :: kind :: rest ->
            if Bitwise.and 31 kind == 7 then
                h264Size rest

            else
                Nothing

        0 :: 0 :: 0 :: 1 :: kind :: rest ->
            if Bitwise.and 31 kind == 7 then
                h264Size rest

            else
                Nothing

        -- VP8: the lowest bit of the first byte is 0, and after a start code comes the size.
        flags :: _ :: _ :: 0x9D :: 0x01 :: 0x2A :: widthLow :: widthHigh :: heightLow :: heightHigh :: _ ->
            if Bitwise.and 1 flags == 0 then
                notEmpty
                    { width = widthLow + 256 * Bitwise.and 63 widthHigh
                    , height = heightLow + 256 * Bitwise.and 63 heightHigh
                    }

            else
                Nothing

        _ ->
            Nothing


notEmpty : { width : Int, height : Int } -> Maybe { width : Int, height : Int }
notEmpty found =
    if found.width > 0 && found.height > 0 then
        Just found

    else
        Nothing


{-| Enough of them for the size.
-}
firstBytes : Bytes -> List Int
firstBytes data =
    let
        step : ( Int, List Int ) -> Bytes.Decode.Decoder (Bytes.Decode.Step ( Int, List Int ) (List Int))
        step ( left, done ) =
            if left <= 0 then
                Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse done))

            else
                Bytes.Decode.map (\byte -> Bytes.Decode.Loop ( left - 1, byte :: done )) Bytes.Decode.unsignedInt8
    in
    Bytes.Decode.decode (Bytes.Decode.loop ( min 80 (Bytes.width data), [] ) step) data |> Maybe.withDefault []


{-| From a sequence parameter set (ITU-T H.264, 7.3.2.1.1), after its first byte. Those of the profiles that browsers
send in calls (baseline, main and extended): the others have more in front of the size.
-}
h264Size : List Int -> Maybe { width : Int, height : Int }
h264Size bytes =
    case bytes of
        profile :: _ :: _ :: rest ->
            if List.member profile [ 66, 77, 88 ] then
                let
                    bits : FlatArray Int
                    bits =
                        List.foldl
                            (\byte ( zeros, done ) ->
                                -- A 3 after two zeros is only there so that nothing looks like a start code.
                                if zeros >= 2 && byte == 3 then
                                    ( 0, done )

                                else if byte == 0 then
                                    ( zeros + 1, 0 :: done )

                                else
                                    ( 0, byte :: done )
                            )
                            ( 0, [] )
                            rest
                            |> Tuple.second
                            |> List.reverse
                            |> List.map Bytes.Encode.unsignedInt8
                            |> Bytes.Encode.sequence
                            |> Bytes.Encode.encode
                            |> Bits.bitWords

                    flag : Int -> Int
                    flag pos =
                        Bits.peek bits pos 1

                    -- The set's number, and how pictures are numbered
                    orderKindAt : Int
                    orderKindAt =
                        0 |> skipNumbers 2 bits

                    ( orderKind, orderAt ) =
                        readNumber bits orderKindAt

                    referencesAt : Int
                    referencesAt =
                        case orderKind of
                            0 ->
                                skipNumbers 1 bits orderAt

                            1 ->
                                let
                                    ( cycle, cycleAt ) =
                                        readNumber bits (skipNumbers 2 bits (orderAt + 1))
                                in
                                skipNumbers (min 255 cycle) bits cycleAt

                            _ ->
                                orderAt

                    ( blocksAcross, acrossAt ) =
                        readNumber bits (skipNumbers 1 bits referencesAt + 1)

                    ( blocksDown, framesOnlyAt ) =
                        readNumber bits acrossAt

                    -- 1, or 2 for a video that may be interlaced: those are counted in pairs of rows.
                    fields : Int
                    fields =
                        2 - flag framesOnlyAt

                    croppedAt : Int
                    croppedAt =
                        framesOnlyAt + 1 + fields

                    ( ( left, right ), ( top, bottom ) ) =
                        if flag croppedAt == 1 then
                            let
                                ( cropLeft, rightAt ) =
                                    readNumber bits (croppedAt + 1)

                                ( cropRight, topAt ) =
                                    readNumber bits rightAt

                                ( cropTop, bottomAt ) =
                                    readNumber bits topAt
                            in
                            ( ( cropLeft, cropRight ), ( cropTop, readNumber bits bottomAt |> Tuple.first ) )

                        else
                            ( ( 0, 0 ), ( 0, 0 ) )
                in
                notEmpty
                    { width = 16 * (blocksAcross + 1) - 2 * (left + right)
                    , height = fields * (16 * (blocksDown + 1) - 2 * (top + bottom))
                    }

            else
                Nothing

        _ ->
            Nothing


{-| A number written as many zeros as it has bits after its first, and then it plus 1 (Exp-Golomb), and where the next
one is.
-}
readNumber : FlatArray Int -> Int -> ( Int, Int )
readNumber bits pos =
    let
        zeros : Int
        zeros =
            List.range 0 14 |> List.filter (\count -> Bits.peek bits pos (count + 1) == 0) |> List.length
    in
    ( Bits.peek bits (pos + zeros) (zeros + 1) - 1, pos + 2 * zeros + 1 )


skipNumbers : Int -> FlatArray Int -> Int -> Int
skipNumbers count bits pos =
    List.foldl (\_ at -> readNumber bits at |> Tuple.second) pos (List.range 1 count)
