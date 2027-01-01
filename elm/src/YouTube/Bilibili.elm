module YouTube.Bilibili exposing
    ( Details
    , decodeDetails
    , decodePopular
    , decodeRelated
    , decodeSearch
    , decodeStreams
    , decodeVisitor
    , detailsRequest
    , popularRequest
    , relatedRequest
    , searchRequest
    , streamsRequest
    , visitorRequest
    )

{-| bilibili without an account, asked as its website asks: a visitor's cookie first, then what a video is, then its
streams. A part of a list is a page number. Only a video's first part is played.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Clock
import Hex
import Json.Decode
import YouTube.Api
import YouTube.Types


{-| What is known about a video before its streams.
-}
type alias Details =
    { title : String
    , channel : String
    , description : String
    , views : Int
    , seconds : Int
    , thumbnail : String
    , -- The number of its first part.
      part : Int
    }


headers : List ( String, String )
headers =
    [ ( "User-Agent"
      , "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/138.0 Safari/537.36"
      )
    , ( "Referer", "https://www.bilibili.com/" )
    ]


request : String -> YouTube.Api.Request
request path =
    { url = "https://api.bilibili.com/x/" ++ path, headers = headers, body = Nothing }


visitorRequest : YouTube.Api.Request
visitorRequest =
    request "frontend/finger/spi"


decodeVisitor : Json.Decode.Decoder (Result String String)
decodeVisitor =
    answer (Json.Decode.at [ "data", "b_3" ] Json.Decode.string)


detailsRequest : { visitor : String, id : String } -> YouTube.Api.Request
detailsRequest { visitor, id } =
    let
        plain : YouTube.Api.Request
        plain =
            request ("web-interface/view?bvid=" ++ id)
    in
    { plain | headers = ( "Cookie", "buvid3=" ++ visitor ) :: plain.headers }


{-| bilibili says in `code` whether it worked, and why not in `message`.
-}
answer : Json.Decode.Decoder a -> Json.Decode.Decoder (Result String a)
answer decoder =
    Json.Decode.field "code" Json.Decode.int
        |> Json.Decode.andThen
            (\code ->
                if code == 0 then
                    Json.Decode.map Ok decoder

                else
                    Json.Decode.oneOf [ Json.Decode.field "message" Json.Decode.string, Json.Decode.succeed "" ]
                        |> Json.Decode.map
                            (\message -> Err ("bilibili says: " ++ message ++ " (" ++ String.fromInt code ++ ")"))
            )


decodeDetails : Json.Decode.Decoder (Result String Details)
decodeDetails =
    answer
        (Json.Decode.field "data"
            (Json.Decode.map7 Details
                (Json.Decode.field "title" Json.Decode.string)
                (Json.Decode.at [ "owner", "name" ] Json.Decode.string)
                (Json.Decode.field "desc" Json.Decode.string)
                (Json.Decode.at [ "stat", "view" ] Json.Decode.int)
                (Json.Decode.field "duration" Json.Decode.int)
                (Json.Decode.field "pic" Json.Decode.string |> Json.Decode.map thumbnail)
                (Json.Decode.field "cid" Json.Decode.int)
            )
        )


{-| `try_look` gets what the website shows those who aren't logged in: up to 1080p.
-}
streamsRequest : { id : String, part : Int } -> YouTube.Api.Request
streamsRequest { id, part } =
    request ("player/playurl?bvid=" ++ id ++ "&cid=" ++ String.fromInt part ++ "&fnval=16&try_look=1&qn=80")


type alias Stream =
    { codecs : String
    , width : Int
    , height : Int
    , framesPerSecond : Float
    , bandwidth : Int
    , url : String
    , indexEnd : Int
    }


decodeStreams : Details -> Json.Decode.Decoder (Result String YouTube.Api.Info)
decodeStreams details =
    answer
        (Json.Decode.at [ "data", "dash" ]
            (Json.Decode.map2 Tuple.pair
                (Json.Decode.field "video" (Json.Decode.list decodeStream))
                (Json.Decode.field "audio" (Json.Decode.list decodeStream))
            )
        )
        |> Json.Decode.map
            (Result.andThen
                (\( pictures, sounds ) ->
                    let
                        formats : List YouTube.Api.Format
                        formats =
                            List.filterMap
                                (\stream ->
                                    if String.startsWith "avc1" stream.codecs then
                                        Just (format (min stream.width stream.height) stream)

                                    else
                                        Nothing
                                )
                                pictures
                                |> List.sortBy (\{ lines } -> -lines)

                        sound : Maybe Stream
                        sound =
                            List.filter (\stream -> stream.codecs == "mp4a.40.2") sounds
                                |> List.sortBy (\stream -> -stream.bandwidth)
                                |> List.head
                    in
                    case ( formats, sound ) of
                        ( _ :: _, Just best ) ->
                            Ok
                                { title = details.title
                                , channel = details.channel
                                , channelId = Nothing
                                , thumbnail = details.thumbnail
                                , description = details.description
                                , views = details.views
                                , seconds = details.seconds
                                , formats = formats
                                , sound = format 0 best
                                }

                        _ ->
                            Err "bilibili gave no version of it that can be played here."
                )
            )


format : Int -> Stream -> YouTube.Api.Format
format lines stream =
    { lines = lines
    , framesPerSecond = round stream.framesPerSecond
    , source = YouTube.Api.OneFile { url = stream.url, headers = headers, start = stream.indexEnd + 1 }
    }


decodeStream : Json.Decode.Decoder Stream
decodeStream =
    Json.Decode.map7 Stream
        (Json.Decode.field "codecs" Json.Decode.string)
        (Json.Decode.oneOf [ Json.Decode.field "width" Json.Decode.int, Json.Decode.succeed 0 ])
        (Json.Decode.oneOf [ Json.Decode.field "height" Json.Decode.int, Json.Decode.succeed 0 ])
        (Json.Decode.oneOf
            [ Json.Decode.field "frameRate" Json.Decode.string
                |> Json.Decode.map (\text -> String.toFloat text |> Maybe.withDefault 0)
            , Json.Decode.succeed 0
            ]
        )
        (Json.Decode.field "bandwidth" Json.Decode.int)
        (Json.Decode.field "baseUrl" Json.Decode.string)
        (Json.Decode.at [ "segment_base", "index_range" ] Json.Decode.string
            |> Json.Decode.andThen
                (\range ->
                    case String.split "-" range of
                        [ _, end ] ->
                            case String.toInt end of
                                Just number ->
                                    Json.Decode.succeed number

                                Nothing ->
                                    Json.Decode.fail "it isn't a range"

                        _ ->
                            Json.Decode.fail "it isn't a range"
                )
        )



-- LISTS


searchRequest : String -> Int -> YouTube.Api.Request
searchRequest query page =
    request ("web-interface/search/all/v2?keyword=" ++ encodePercent query ++ "&page=" ++ String.fromInt page)


{-| For an address: all but letters and digits as the hexadecimal numbers of their UTF-8 bytes.
-}
encodePercent : String -> String
encodePercent text =
    let
        bytes : Bytes
        bytes =
            Bytes.Encode.encode (Bytes.Encode.string text)

        byte : Int -> String
        byte value =
            if value < 128 && Char.isAlphaNum (Char.fromCode value) then
                String.fromChar (Char.fromCode value)

            else
                "%" ++ String.padLeft 2 '0' (String.toUpper (Hex.toString value))

        step : ( Int, List String ) -> Bytes.Decode.Decoder (Bytes.Decode.Step ( Int, List String ) String)
        step ( left, done ) =
            if left <= 0 then
                Bytes.Decode.succeed (Bytes.Decode.Done (String.concat (List.reverse done)))

            else
                Bytes.Decode.map
                    (\value -> Bytes.Decode.Loop ( left - 1, byte value :: done ))
                    Bytes.Decode.unsignedInt8
    in
    Bytes.Decode.decode (Bytes.Decode.loop ( Bytes.width bytes, [] ) step) bytes |> Maybe.withDefault ""


popularRequest : Int -> YouTube.Api.Request
popularRequest page =
    request ("web-interface/popular?ps=30&pn=" ++ String.fromInt page)


relatedRequest : String -> YouTube.Api.Request
relatedRequest id =
    request ("web-interface/archive/related?bvid=" ++ id)


{-| Its pictures' server makes them the size asked for.
-}
thumbnail : String -> String
thumbnail url =
    if String.isEmpty url then
        ""

    else
        (if String.startsWith "//" url then
            "https:" ++ url

         else
            String.replace "http://" "https://" url
        )
            ++ "@320w_180h_1c.jpg"


{-| A page of search results. It is one of many kinds of them, of which only the videos are wanted.
-}
decodeSearch : Int -> Json.Decode.Decoder (Result String YouTube.Api.Page)
decodeSearch page =
    answer
        (Json.Decode.field "data"
            (Json.Decode.map2 Tuple.pair
                (Json.Decode.field "numPages" Json.Decode.int)
                (Json.Decode.field "result"
                    (Json.Decode.list
                        (Json.Decode.field "result_type" Json.Decode.string
                            |> Json.Decode.andThen
                                (\kind ->
                                    if kind == "video" then
                                        Json.Decode.field "data" (videos decodeFound)

                                    else
                                        Json.Decode.succeed []
                                )
                        )
                    )
                )
            )
        )
        |> Json.Decode.map
            (Result.map
                (\( pages, found ) ->
                    { items = List.concat found
                    , more =
                        if page < pages then
                            Just (String.fromInt (page + 1))

                        else
                            Nothing
                    }
                )
            )


decodePopular : Int -> Json.Decode.Decoder (Result String YouTube.Api.Page)
decodePopular page =
    answer
        (Json.Decode.field "data"
            (Json.Decode.map2 Tuple.pair
                (Json.Decode.field "no_more" Json.Decode.bool)
                (Json.Decode.field "list" (videos decodeListed))
            )
        )
        |> Json.Decode.map
            (Result.map
                (\( noMore, found ) ->
                    { items = found
                    , more =
                        if noMore then
                            Nothing

                        else
                            Just (String.fromInt (page + 1))
                    }
                )
            )


decodeRelated : Json.Decode.Decoder (Result String YouTube.Api.Page)
decodeRelated =
    answer (Json.Decode.field "data" (videos decodeListed))
        |> Json.Decode.map (Result.map (\found -> { items = found, more = Nothing }))


{-| Those of a list that are videos.
-}
videos : Json.Decode.Decoder YouTube.Api.Video -> Json.Decode.Decoder (List YouTube.Api.Item)
videos decoder =
    Json.Decode.list (Json.Decode.maybe decoder)
        |> Json.Decode.map (List.filterMap (Maybe.map YouTube.Api.VideoItem))


video : String -> String -> String -> String -> String -> Int -> Int -> YouTube.Api.Video
video id title channel picture length views published =
    { id = YouTube.Types.BilibiliVideo id
    , title = plainText title
    , channel = channel
    , channelId = Nothing
    , thumbnail = thumbnail picture
    , length = length
    , views = YouTube.Api.viewsText views
    , age = YouTube.Api.At published
    , isShort = False
    }


{-| As popular and related videos are given.
-}
decodeListed : Json.Decode.Decoder YouTube.Api.Video
decodeListed =
    Json.Decode.map7 video
        (Json.Decode.field "bvid" Json.Decode.string)
        (Json.Decode.field "title" Json.Decode.string)
        (Json.Decode.at [ "owner", "name" ] Json.Decode.string)
        (Json.Decode.field "pic" Json.Decode.string)
        (Json.Decode.field "duration" Json.Decode.int |> Json.Decode.map (\seconds -> Clock.longClock (seconds * 1000)))
        (Json.Decode.at [ "stat", "view" ] Json.Decode.int)
        (Json.Decode.field "pubdate" Json.Decode.int)


{-| As search results are given.
-}
decodeFound : Json.Decode.Decoder YouTube.Api.Video
decodeFound =
    Json.Decode.map7 video
        (Json.Decode.field "bvid" Json.Decode.string)
        (Json.Decode.field "title" Json.Decode.string)
        (Json.Decode.field "author" Json.Decode.string)
        (Json.Decode.field "pic" Json.Decode.string)
        (Json.Decode.field "duration" Json.Decode.string |> Json.Decode.map paddedSeconds)
        (Json.Decode.field "play" Json.Decode.int)
        (Json.Decode.field "pubdate" Json.Decode.int)


{-| A found length such as "5:0" as "5:00".
-}
paddedSeconds : String -> String
paddedSeconds length =
    case String.split ":" length of
        [ minutes, seconds ] ->
            minutes ++ ":" ++ String.padLeft 2 '0' seconds

        _ ->
            length


{-| A found title marks the words searched for with tags.
-}
plainText : String -> String
plainText title =
    title
        |> String.replace "<em class=\"keyword\">" ""
        |> String.replace "</em>" ""
        |> String.replace "&amp;" "&"
        |> String.replace "&quot;" "\""
        |> String.replace "&#39;" "'"
