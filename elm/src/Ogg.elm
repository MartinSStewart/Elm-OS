module Ogg exposing
    ( Read, isOgg, firstPackets
    , Packets, fromPage
    , Packet, next, bytes
    )

{-| Finds the packets of a sound in an Ogg file (RFC 3533): the file is a row of pages, each with the
packets of one of its streams (a file can have more, such as a video's picture), and a packet can go on
in the next page. What is in the packets is up to the format of the sound (Vorbis.elm).

Page checksums aren't looked at.

@docs Read, isOgg, firstPackets
@docs Packets, fromPage
@docs Packet, next, bytes

-}

import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode


{-| The bytes of the file from one place up to another (cut to the file).
-}
type alias Read =
    Int -> Int -> Bytes


{-| Whether a file starts as an Ogg file does.
-}
isOgg : Read -> Bool
isOgg read =
    Bytes.Decode.decode (Bytes.Decode.unsignedInt32 Bytes.BE) (read 0 4) == Just capturePattern


{-| "OggS", which every page starts with.
-}
capturePattern : Int
capturePattern =
    0x4F676753



-- PAGES


type alias Page =
    { -- Whether it starts with the rest of a packet from the stream's page before
      continues : Bool
    , -- Whether it is the first or last of its stream
      isFirst : Bool
    , isLast : Bool
    , -- How many samples the sound has up to the end of the last packet that ends on this page;
      -- Nothing if none does
      samples : Maybe Int
    , stream : Int
    , -- Where the packets' bytes start, and the length of each part of a packet
      dataAt : Int
    , parts : List Part
    , end : Int
    }


type alias Part =
    { size : Int
    , -- Whether the packet ends with it, and doesn't go on in the next page
      isEnd : Bool
    }


headerSize : Int
headerSize =
    27


pageAt : Read -> Int -> Maybe Page
pageAt read offset =
    let
        header : Bytes
        header =
            read offset (offset + headerSize + 255)

        fields : Bytes.Decode.Decoder { pattern : Int, flags : Int, low : Int, high : Int, stream : Int }
        fields =
            Bytes.Decode.map5
                (\pattern flags low high stream ->
                    { pattern = pattern, flags = flags, low = low, high = high, stream = stream }
                )
                (Bytes.Decode.unsignedInt32 Bytes.BE)
                (Bytes.Decode.map2 (\_ flags -> flags) Bytes.Decode.unsignedInt8 Bytes.Decode.unsignedInt8)
                (Bytes.Decode.unsignedInt32 Bytes.LE)
                (Bytes.Decode.unsignedInt32 Bytes.LE)
                (Bytes.Decode.unsignedInt32 Bytes.LE)

        sizes : Bytes.Decode.Decoder (List Int)
        sizes =
            -- The page's number and checksum are passed over.
            Bytes.Decode.map2 (\_ count -> count) (Bytes.Decode.bytes 8) Bytes.Decode.unsignedInt8
                |> Bytes.Decode.andThen (\count -> Bytes.Decode.loop ( count, [] ) size)
    in
    case Bytes.Decode.decode (Bytes.Decode.map2 Tuple.pair fields sizes) header of
        Just ( found, pageSizes ) ->
            if found.pattern == capturePattern then
                let
                    dataAt : Int
                    dataAt =
                        offset + headerSize + List.length pageSizes
                in
                Just
                    { continues = Bitwise.and 1 found.flags /= 0
                    , isFirst = Bitwise.and 2 found.flags /= 0
                    , isLast = Bitwise.and 4 found.flags /= 0
                    , samples =
                        if found.low == 0xFFFFFFFF && found.high == 0xFFFFFFFF then
                            Nothing

                        else
                            Just (found.low + 4294967296 * found.high)
                    , stream = found.stream
                    , dataAt = dataAt
                    , parts = toParts pageSizes 0 []
                    , end = dataAt + List.sum pageSizes
                    }

            else
                Nothing

        Nothing ->
            Nothing


size : ( Int, List Int ) -> Bytes.Decode.Decoder (Bytes.Decode.Step ( Int, List Int ) (List Int))
size ( left, sizes ) =
    if left <= 0 then
        Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse sizes))

    else
        Bytes.Decode.map (\found -> Bytes.Decode.Loop ( left - 1, found :: sizes )) Bytes.Decode.unsignedInt8


{-| A packet's length is the sum of numbers up to 255, the last of which is less than that.
-}
toParts : List Int -> Int -> List Part -> List Part
toParts sizes sum parts =
    case sizes of
        first :: rest ->
            if first == 255 then
                toParts rest (sum + 255) parts

            else
                toParts rest 0 ({ size = sum + first, isEnd = True } :: parts)

        [] ->
            List.reverse
                (if sum > 0 then
                    { size = sum, isEnd = False } :: parts

                 else
                    parts
                )


{-| The first packet of each stream in the file, with the stream's number. They come before all others.
-}
firstPackets : Read -> List ( Int, Bytes )
firstPackets read =
    let
        go : Int -> Int -> List ( Int, Bytes ) -> List ( Int, Bytes )
        go left offset found =
            case pageAt read offset of
                Just page ->
                    if page.isFirst && left > 0 then
                        go (left - 1) page.end (( page.stream, read page.dataAt page.end ) :: found)

                    else
                        List.reverse found

                Nothing ->
                    List.reverse found
    in
    go 50 0 []



-- PACKETS


{-| A place between two packets of a stream.
-}
type Packets
    = Packets
        { stream : Int
        , -- The page it is in, where in it the next packet starts, and its parts from there on
          page : Page
        , at : Int
        , parts : List Part
        , -- Where the page starts, if none of its packets has been given yet
          newPage : Maybe Int
        }


type alias Packet =
    { -- Where its bytes are in the file, from and up to
      ranges : List ( Int, Int )
    , -- Where the page it starts in does, for the first one to start in it
      page : Maybe Int
    , -- As `Page.samples`, for the last one to end in its page
      samples : Maybe Int
    , -- Whether that is the stream's last page
      isLastPage : Bool
    }


{-| The packets of a stream from the first one that starts in the page at this place on, or in the stream's
next page if this is another's. Nothing at the end of the file, and at something that isn't a page.
-}
fromPage : Read -> Int -> Int -> Maybe Packets
fromPage read stream offset =
    pageOf maxPages read stream offset
        |> Maybe.map
            (\( place, page ) ->
                let
                    whole : { stream : Int, page : Page, at : Int, parts : List Part, newPage : Maybe Int }
                    whole =
                        { stream = stream, page = page, at = page.dataAt, parts = page.parts, newPage = Just place }
                in
                case page.parts of
                    first :: rest ->
                        if page.continues then
                            Packets { whole | at = page.dataAt + first.size, parts = rest }

                        else
                            Packets whole

                    [] ->
                        Packets whole
            )


{-| How many pages to look through, more than a file has.
-}
maxPages : Int
maxPages =
    1000000


{-| The first page of a stream from this place on, and where it is.
-}
pageOf : Int -> Read -> Int -> Int -> Maybe ( Int, Page )
pageOf stepsLeft read stream offset =
    if stepsLeft <= 0 then
        Nothing

    else
        case pageAt read offset of
            Just page ->
                if page.stream == stream then
                    Just ( offset, page )

                else
                    pageOf (stepsLeft - 1) read stream page.end

            Nothing ->
                Nothing


{-| The next packet, and the place after it; Nothing at the end. This doesn't read the packet.
-}
next : Read -> Packets -> Maybe ( Packet, Packets )
next read packets =
    nextHelper maxPages read packets


nextHelper : Int -> Read -> Packets -> Maybe ( Packet, Packets )
nextHelper stepsLeft read (Packets place) =
    if stepsLeft <= 0 then
        Nothing

    else
        case place.parts of
            first :: rest ->
                if first.isEnd then
                    Just
                        ( { ranges = [ ( place.at, place.at + first.size ) ]
                          , page = place.newPage
                          , samples = samplesAfter rest place.page
                          , isLastPage = place.page.isLast
                          }
                        , Packets { place | at = place.at + first.size, parts = rest, newPage = Nothing }
                        )

                else
                    goOn maxPages read place.stream place.page.end [ ( place.at, place.at + first.size ) ]
                        |> Maybe.map (Tuple.mapFirst (\packet -> { packet | page = place.newPage }))

            [] ->
                if place.page.isLast then
                    Nothing

                else
                    fromPage read place.stream place.page.end |> Maybe.andThen (nextHelper (stepsLeft - 1) read)


samplesAfter : List Part -> Page -> Maybe Int
samplesAfter rest page =
    if List.any .isEnd rest then
        Nothing

    else
        page.samples


{-| The rest of a packet, whose first parts are these (the last one first).
-}
goOn : Int -> Read -> Int -> Int -> List ( Int, Int ) -> Maybe ( Packet, Packets )
goOn stepsLeft read stream offset ranges =
    if stepsLeft <= 0 then
        Nothing

    else
        case pageOf maxPages read stream offset of
            Just ( _, page ) ->
                case page.parts of
                    first :: rest ->
                        let
                            all : List ( Int, Int )
                            all =
                                ( page.dataAt, page.dataAt + first.size ) :: ranges
                        in
                        if first.isEnd then
                            Just
                                ( { ranges = List.reverse all
                                  , page = Nothing
                                  , samples = samplesAfter rest page
                                  , isLastPage = page.isLast
                                  }
                                , Packets
                                    { stream = stream
                                    , page = page
                                    , at = page.dataAt + first.size
                                    , parts = rest
                                    , newPage = Just offset
                                    }
                                )

                        else
                            goOn (stepsLeft - 1) read stream page.end all

                    [] ->
                        goOn (stepsLeft - 1) read stream page.end ranges

            Nothing ->
                Nothing


bytes : Read -> Packet -> Bytes
bytes read packet =
    case packet.ranges of
        [ ( from, to ) ] ->
            read from to

        _ ->
            List.map (\( from, to ) -> Bytes.Encode.bytes (read from to)) packet.ranges
                |> Bytes.Encode.sequence
                |> Bytes.Encode.encode
