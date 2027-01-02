module YouTube.Vimeo exposing
    ( Config
    , configRequest
    , decodeFeed
    , decodePlaylist
    , feedRequest
    , parseConfig
    , playlistRequest
    )

{-| Vimeo without an account: its embedded player's page says what a video is and where the list of its streams is, and
channels and people have feeds of their newest videos. Searching needs an account, so there is none.

Some videos can't be played: those whose owner doesn't let other sites show them, and copy protected ones.

-}

import Clock
import Date
import Json.Decode
import SeqDict
import Time
import YouTube.Api
import YouTube.Types


{-| What the player's page says about a video.
-}
type alias Config =
    { title : String
    , channel : String
    , channelId : Maybe YouTube.Types.ChannelId
    , thumbnail : String
    , seconds : Int
    , -- Where the list of its streams is.
      playlist : String
    }


request : String -> YouTube.Api.Request
request url =
    { url = url, headers = [ ( "User-Agent", "Mozilla/5.0" ) ], body = Nothing }


{-| The id is the video's number, maybe with "/" and its key.
-}
configRequest : String -> YouTube.Api.Request
configRequest id =
    request
        (case String.split "/" id of
            [ number, key ] ->
                "https://player.vimeo.com/video/" ++ number ++ "?h=" ++ key

            _ ->
                "https://player.vimeo.com/video/" ++ id
        )


{-| The page sets `window.playerConfig` to all of it, as JSON.
-}
parseConfig : String -> Result String Config
parseConfig html =
    case String.split "window.playerConfig = " html of
        _ :: after :: _ ->
            String.split "</script>" after
                |> List.head
                |> Maybe.withDefault ""
                |> Json.Decode.decodeString decodeConfig
                |> Result.mapError (\_ -> "Vimeo's answer wasn't understood: it may have changed how it works.")
                |> Result.andThen identity

        _ ->
            Err "Vimeo doesn't let this video be played outside its website."


decodeConfig : Json.Decode.Decoder (Result String Config)
decodeConfig =
    Json.Decode.map2 Tuple.pair
        (Json.Decode.field "video" decodeVideo)
        (Json.Decode.maybe
            (Json.Decode.at [ "request", "files", "dash" ]
                (Json.Decode.field "default_cdn" Json.Decode.string
                    |> Json.Decode.andThen (\cdn -> Json.Decode.at [ "cdns", cdn, "avc_url" ] Json.Decode.string)
                )
            )
        )
        |> Json.Decode.map
            (\( video, playlist ) ->
                case playlist of
                    Just url ->
                        -- Those that are copy protected say so in the address, and only DRM players can play them.
                        if String.contains "/drm/" url then
                            Err "This video is copy protected, so it can't be played here."

                        else
                            Ok { video | playlist = url }

                    Nothing ->
                        Err "Vimeo gave no version of it that can be played here."
            )


decodeVideo : Json.Decode.Decoder Config
decodeVideo =
    Json.Decode.map5
        (\title ( channel, channelId ) thumbnail seconds playlist ->
            { title = title
            , channel = channel
            , channelId = channelId
            , thumbnail = thumbnail
            , seconds = seconds
            , playlist = playlist
            }
        )
        (Json.Decode.field "title" Json.Decode.string)
        (Json.Decode.map2
            (\name url -> ( name, channelOfAddress url ))
            (Json.Decode.at [ "owner", "name" ] Json.Decode.string)
            (Json.Decode.at [ "owner", "url" ] Json.Decode.string)
        )
        (Json.Decode.oneOf
            [ Json.Decode.field "thumbnail_url" Json.Decode.string |> Json.Decode.map (\url -> url ++ "_320")
            , Json.Decode.succeed ""
            ]
        )
        (Json.Decode.field "duration" Json.Decode.int)
        (Json.Decode.succeed "")


channelOfAddress : String -> Maybe YouTube.Types.ChannelId
channelOfAddress url =
    case YouTube.Api.target url of
        Just (YouTube.Api.ChannelTarget channelId) ->
            Just channelId

        Just (YouTube.Api.VideoTarget _) ->
            Nothing

        Nothing ->
            Nothing


playlistRequest : Config -> YouTube.Api.Request
playlistRequest config =
    request config.playlist



-- STREAMS


type alias Stream =
    { codecs : String
    , height : Int
    , width : Int
    , framesPerSecond : Float
    , bitrate : Int
    , baseUrl : String
    , before : String
    , index : String
    , segments : List String
    }


{-| The list of a video's streams. Its addresses count from its own.
-}
decodePlaylist : Config -> Json.Decode.Decoder (Result String YouTube.Api.Info)
decodePlaylist config =
    Json.Decode.map3
        (\baseUrl pictures sounds ->
            let
                root : String
                root =
                    resolve config.playlist baseUrl

                formats : List YouTube.Api.Format
                formats =
                    List.filterMap
                        (\stream ->
                            if String.startsWith "avc1" stream.codecs then
                                Just (format root (min stream.width stream.height) stream)

                            else
                                Nothing
                        )
                        pictures
                        |> List.sortBy (\{ lines } -> -lines)

                sound : Maybe Stream
                sound =
                    List.filter (\stream -> stream.codecs == "mp4a.40.2") sounds
                        |> List.sortBy (\stream -> -stream.bitrate)
                        |> List.head
            in
            case ( formats, sound ) of
                ( _ :: _, Just best ) ->
                    Ok
                        { title = config.title
                        , channel = config.channel
                        , channelId = config.channelId
                        , thumbnail = config.thumbnail
                        , description = ""
                        , views = 0
                        , seconds = config.seconds
                        , formats = formats
                        , sound = format root 0 best
                        }

                _ ->
                    Err "Vimeo gave no version of it that can be played here."
        )
        (Json.Decode.field "base_url" Json.Decode.string)
        (Json.Decode.field "video" (Json.Decode.list decodeStream))
        (Json.Decode.field "audio" (Json.Decode.list decodeStream))


decodeStream : Json.Decode.Decoder Stream
decodeStream =
    Json.Decode.map8
        (\codecs ( width, height ) framesPerSecond bitrate baseUrl before index segments ->
            { codecs = codecs
            , width = width
            , height = height
            , framesPerSecond = framesPerSecond
            , bitrate = bitrate
            , baseUrl = baseUrl
            , before = before
            , index = index
            , segments = segments
            }
        )
        (Json.Decode.field "codecs" Json.Decode.string)
        (Json.Decode.map2 Tuple.pair
            (Json.Decode.oneOf [ Json.Decode.field "width" Json.Decode.int, Json.Decode.succeed 0 ])
            (Json.Decode.oneOf [ Json.Decode.field "height" Json.Decode.int, Json.Decode.succeed 0 ])
        )
        (Json.Decode.oneOf [ Json.Decode.field "framerate" Json.Decode.float, Json.Decode.succeed 0 ])
        (Json.Decode.field "bitrate" Json.Decode.int)
        (Json.Decode.field "base_url" Json.Decode.string)
        (Json.Decode.field "init_segment" Json.Decode.string)
        (Json.Decode.field "index_segment" Json.Decode.string)
        (Json.Decode.field "segments" (Json.Decode.list (Json.Decode.field "url" Json.Decode.string)))


format : String -> Int -> Stream -> YouTube.Api.Format
format root lines stream =
    let
        base : String
        base =
            resolve root stream.baseUrl
    in
    { lines = lines
    , framesPerSecond = round stream.framesPerSecond
    , source =
        YouTube.Api.Segmented
            { before = stream.before
            , index = resolve base stream.index
            , pieces =
                List.foldl
                    (\url pieces ->
                        case firstByte url of
                            Just from ->
                                SeqDict.insert from (resolve base url) pieces

                            Nothing ->
                                pieces
                    )
                    SeqDict.empty
                    stream.segments
            }
    }


{-| A piece's address ends in "range=1257-195247": the bytes of the whole file that it is.
-}
firstByte : String -> Maybe Int
firstByte url =
    case String.split "range=" url |> List.reverse of
        last :: _ :: _ ->
            String.split "-" last |> List.head |> Maybe.andThen String.toInt

        _ ->
            Nothing


{-| The address that `relative` means in a file at `base`.
-}
resolve : String -> String -> String
resolve base relative =
    if relative == "" then
        base

    else if String.startsWith "https://" relative then
        relative

    else
        let
            folders : List String
            folders =
                String.split "?" base
                    |> List.head
                    |> Maybe.withDefault ""
                    |> String.split "/"
                    |> List.reverse
                    |> List.drop 1

            {- How many folders up it goes, and what is left of it then. -}
            up : Int -> String -> ( Int, String )
            up stepsLeft path =
                if stepsLeft > 0 && String.startsWith "../" path then
                    up (stepsLeft - 1) (String.dropLeft 3 path) |> Tuple.mapFirst ((+) 1)

                else
                    ( 0, path )

            ( count, rest ) =
                up 20 relative
        in
        String.join "/" (List.reverse (List.drop count folders)) ++ "/" ++ rest



-- FEEDS


{-| The newest videos of a channel or a person.
-}
feedRequest : String -> YouTube.Api.Request
feedRequest name =
    request ("https://vimeo.com/" ++ name ++ "/videos/rss")


{-| The channel a feed is of, and its videos, the newest first.
-}
decodeFeed : String -> String -> ( YouTube.Api.Channel, List YouTube.Api.Video )
decodeFeed name xml =
    case String.split "<item>" xml of
        channel :: items ->
            ( { id = YouTube.Types.VimeoChannel name
              , name =
                    case YouTube.Api.inside "title" channel of
                        "" ->
                            name

                        title ->
                            String.replace "Vimeo / " "" title
              , about = ""
              , avatar = ""
              }
            , List.filterMap feedVideo items
            )

        [] ->
            ( { id = YouTube.Types.VimeoChannel name, name = name, about = "", avatar = "" }, [] )


{-| The value of the attribute that this text comes before, as `url="` does.
-}
attribute : String -> String -> String
attribute before item =
    case String.split before item of
        _ :: after :: _ ->
            String.split "\"" after |> List.head |> Maybe.withDefault ""

        _ ->
            ""


feedVideo : String -> Maybe YouTube.Api.Video
feedVideo item =
    case YouTube.Api.target (attribute "<media:player url=\"" item) of
        Just (YouTube.Api.VideoTarget id) ->
            Just
                { id = id
                , title = YouTube.Api.inside "title" item
                , channel =
                    case String.split "scheme=\"urn:ebu\">" item of
                        _ :: after :: _ ->
                            String.split "</media:credit>" after |> List.head |> Maybe.withDefault ""

                        _ ->
                            ""
                , channelId = Nothing
                , thumbnail =
                    attribute "<media:thumbnail height=\"540\" width=\"960\" url=\"" item
                        |> String.replace "_960?" "_320?"
                , length =
                    case String.toInt (attribute "medium=\"video\" duration=\"" item) of
                        Just seconds ->
                            Clock.longClock (seconds * 1000)

                        Nothing ->
                            ""
                , views = ""
                , age =
                    case time (YouTube.Api.inside "pubDate" item) of
                        Just seconds ->
                            YouTube.Api.At seconds

                        Nothing ->
                            YouTube.Api.Ago ""
                , isShort = False
                }

        Just (YouTube.Api.ChannelTarget _) ->
            Nothing

        Nothing ->
            Nothing


{-| A time such as "Thu, 24 Dec 2026 10:19:11 -0500", in seconds since 1970.
-}
time : String -> Maybe Int
time text =
    case String.words text of
        [ _, day, month, year, clock, zone ] ->
            let
                offset : Int
                offset =
                    case String.toInt (String.dropLeft 1 zone) of
                        Just hoursAndMinutes ->
                            (hoursAndMinutes // 100 * 3600 + modBy 100 hoursAndMinutes * 60)
                                * (if String.startsWith "-" zone then
                                    -1

                                   else
                                    1
                                  )

                        Nothing ->
                            0
            in
            case
                ( ( String.toInt day, monthNumber month, String.toInt year )
                , List.map String.toInt (String.split ":" clock)
                )
            of
                ( ( Just dayNumber, Just monthOfYear, Just yearNumber ), [ Just hour, Just minute, Just second ] ) ->
                    Just
                        ((Date.toRataDie (Date.fromCalendarDate yearNumber monthOfYear dayNumber) - 719163)
                            * 86400
                            + hour
                            * 3600
                            + minute
                            * 60
                            + second
                            - offset
                        )

                _ ->
                    Nothing

        _ ->
            Nothing


monthNumber : String -> Maybe Time.Month
monthNumber name =
    [ ( "Jan", Time.Jan )
    , ( "Feb", Time.Feb )
    , ( "Mar", Time.Mar )
    , ( "Apr", Time.Apr )
    , ( "May", Time.May )
    , ( "Jun", Time.Jun )
    , ( "Jul", Time.Jul )
    , ( "Aug", Time.Aug )
    , ( "Sep", Time.Sep )
    , ( "Oct", Time.Oct )
    , ( "Nov", Time.Nov )
    , ( "Dec", Time.Dec )
    ]
        |> List.filter (\( short, _ ) -> short == name)
        |> List.head
        |> Maybe.map Tuple.second
