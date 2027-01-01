module YouTube.Api exposing
    ( Age(..)
    , Channel
    , Format
    , Info
    , Item(..)
    , Page
    , Request
    , Source(..)
    , Target(..)
    , Video
    , channelRequest
    , decodeChannel
    , decodeChannelAvatar
    , decodeInfo
    , decodePage
    , decodeRelated
    , errorText
    , feedRequest
    , inside
    , moreOfChannelRequest
    , moreResultsRequest
    , pageRequest
    , parseFeed
    , partRequest
    , relatedRequest
    , searchRequest
    , startRequest
    , target
    , videoAddress
    , videoFrom
    , videoRequest
    , viewsText
    )

{-| What the app shows of a site's videos, and YouTube without an account: the requests, and the decoding of the answers into what the app shows.

There is no public API for this without a key, so these are the ones that YouTube's own website and apps use ("InnerTube"),
as FreeTube, NewPipe and yt-dlp do. They change now and then: if videos stop playing, look at what the first entries that work without
a "PO token" and without a "JS player" are in yt-dlp's list of clients (yt_dlp/extractor/youtube/\_base.py, public domain), and change
`streamsClient` to one of them.

Pages are asked for as the website. Streams are asked for as an app of YouTube's for which the addresses come ready to use: those
the website gets have to go through a program in its JavaScript first, which can't run here. That app is also only given H.264 and AAC,
which are what Elm OS plays.

-}

import Base64
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Date
import Effect
import HtmlParser
import Json.Decode
import Json.Encode
import SeqDict exposing (SeqDict)
import YouTube.Types


{-| For Main's Effect.Http.
-}
type alias Request =
    { url : String, headers : List ( String, String ), body : Maybe Bytes }


type alias Video =
    { id : YouTube.Types.VideoId
    , title : String
    , channel : String
    , channelId : Maybe YouTube.Types.ChannelId
    , -- The address of its picture; empty if it isn't known.
      thumbnail : String
    , -- As YouTube writes them: "10:35", "23M views". Empty when it isn't said.
      length : String
    , views : String
    , age : Age
    , -- One of YouTube's Shorts. Other sites have none.
      isShort : Bool
    }


{-| YouTube says "3 weeks ago" in lists, and the time (in seconds) in feeds.
-}
type Age
    = Ago String
    | At Int


type alias Channel =
    { id : YouTube.Types.ChannelId
    , name : String
    , -- How many subscribers it has, or a description.
      about : String
    , -- The address of its picture; empty if that isn't known, as for Vimeo's channels.
      avatar : String
    }


{-| What a page lists.
-}
type Item
    = VideoItem Video
    | ChannelItem Channel


{-| `more` is what to ask for the next page with.
-}
type alias Page =
    { items : List Item, more : Maybe String }


{-| What there is to know about a video to play it. `formats` have the biggest pictures first.
-}
type alias Info =
    { title : String
    , channel : String
    , channelId : Maybe YouTube.Types.ChannelId
    , thumbnail : String
    , description : String
    , views : Int
    , seconds : Int
    , formats : List Format
    , sound : Format
    }


{-| A stream: an MP4 file in fragments, with only pictures or only sound (Streamed.elm). `lines` is what a quality is
named after (1080 for 1080p): the height, or the width of a video that is taller than wide. It is 0 for sound.
-}
type alias Format =
    { lines : Int, framesPerSecond : Int, source : Source }


{-| Where a stream's parts come from.

`OneFile` is one address, of which any range of bytes can be asked for. `start` is how many bytes there are up to the end
of its index.

`Segmented` is how Vimeo has it: what is before the index comes with the answer about the video (in base64), and the index
and each piece have addresses of their own, the pieces' by the number of their first byte.

-}
type Source
    = OneFile { url : String, headers : List ( String, String ), start : Int }
    | Segmented { before : String, index : String, pieces : SeqDict Int String }



-- REQUESTS


type alias Client =
    { name : String, number : String, version : String, userAgent : String, details : List ( String, String ) }


{-| What pages are asked for as.
-}
pagesClient : Client
pagesClient =
    { name = "WEB"
    , number = "1"
    , version = "2.20260708.00.00"
    , userAgent = "Mozilla/5.0"
    , details = []
    }


{-| What streams are asked for as.
-}
streamsClient : Client
streamsClient =
    { name = "IOS_PRODUCER"
    , number = "92"
    , version = "0.147.945"
    , userAgent = "com.google.ios.youtubeproducer/0.147.945 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)"
    , details =
        [ ( "deviceMake", "Apple" )
        , ( "deviceModel", "iPhone16,2" )
        , ( "osName", "iPhone" )
        , ( "osVersion", "18.3.2.22D82" )
        ]
    }


ask : Client -> String -> List ( String, Json.Encode.Value ) -> Request
ask client endpoint fields =
    { url = "https://www.youtube.com/youtubei/v1/" ++ endpoint ++ "?prettyPrint=false"
    , headers =
        [ ( "Content-Type", "application/json" )
        , ( "User-Agent", client.userAgent )
        , ( "X-YouTube-Client-Name", client.number )
        , ( "X-YouTube-Client-Version", client.version )
        ]
    , body =
        Json.Encode.object
            (( "context"
             , Json.Encode.object
                [ ( "client"
                  , Json.Encode.object
                        (List.map (Tuple.mapSecond Json.Encode.string)
                            (( "clientName", client.name )
                                :: ( "clientVersion", client.version )
                                :: ( "hl", "en" )
                                :: client.details
                            )
                        )
                  )
                ]
             )
                :: fields
            )
            |> Json.Encode.encode 0
            |> Bytes.Encode.string
            |> Bytes.Encode.encode
            |> Just
    }


{-| Asks one of the website's endpoints.
-}
pageRequest : String -> List ( String, Json.Encode.Value ) -> Request
pageRequest =
    ask pagesClient


searchRequest : String -> Request
searchRequest query =
    pageRequest "search" [ ( "query", Json.Encode.string query ) ]


moreResultsRequest : String -> Request
moreResultsRequest more =
    pageRequest "search" [ ( "continuation", Json.Encode.string more ) ]


{-| A channel's newest videos.
-}
channelRequest : String -> Request
channelRequest id =
    pageRequest
        "browse"
        [ ( "browseId", Json.Encode.string id )

        -- The page's Videos tab.
        , ( "params", Json.Encode.string "EgZ2aWRlb3PyBgQKAjoA" )
        ]


moreOfChannelRequest : String -> Request
moreOfChannelRequest more =
    pageRequest "browse" [ ( "continuation", Json.Encode.string more ) ]


{-| The videos YouTube puts beside a video.
-}
relatedRequest : String -> Request
relatedRequest id =
    pageRequest "next" [ ( "videoId", Json.Encode.string id ) ]


videoRequest : String -> Request
videoRequest id =
    ask streamsClient
        "player"
        [ ( "videoId", Json.Encode.string id )
        , ( "contentCheckOk", Json.Encode.bool True )
        , ( "racyCheckOk", Json.Encode.bool True )
        ]


{-| A part of a stream, both ends included; Nothing if it has no such part.
-}
partRequest : { from : Int, to : Int } -> Format -> Maybe Request
partRequest { from, to } format =
    case format.source of
        OneFile file ->
            Just
                { url = file.url
                , headers = ( "Range", "bytes=" ++ String.fromInt from ++ "-" ++ String.fromInt to ) :: file.headers
                , body = Nothing
                }

        Segmented { pieces } ->
            SeqDict.get from pieces |> Maybe.map (\url -> { url = url, headers = [], body = Nothing })


{-| What to ask for to get a stream's start, up to the end of its index.
-}
startRequest : Format -> Request
startRequest format =
    case format.source of
        OneFile file ->
            { url = file.url
            , headers = ( "Range", "bytes=0-" ++ String.fromInt (file.start - 1) ) :: file.headers
            , body = Nothing
            }

        Segmented { index } ->
            { url = index, headers = [], body = Nothing }


{-| A channel's 15 newest videos, with when each came out: much less to download than its page.
-}
feedRequest : String -> Request
feedRequest channelId =
    { url = "https://www.youtube.com/feeds/videos.xml?channel_id=" ++ channelId, headers = [], body = Nothing }


thumbnailUrl : String -> String
thumbnailUrl id =
    "https://i.ytimg.com/vi/" ++ id ++ "/mqdefault.jpg"


{-| Why a request for a page or a video's streams failed.
-}
errorText : Effect.HttpError -> String
errorText error =
    case error of
        Effect.BadBody { status } ->
            if status == 403 || status == 429 then
                -- Its "Sorry..." page: it happens to servers and to shared connections more than to homes.
                "YouTube takes this network's requests for a bot's, and refuses them for now. Try again later."

            else
                Effect.httpErrorToString error

        Effect.BadUrl _ ->
            Effect.httpErrorToString error

        Effect.Timeout ->
            Effect.httpErrorToString error

        Effect.NetworkError _ ->
            Effect.httpErrorToString error

        Effect.Interrupted ->
            Effect.httpErrorToString error

        Effect.FailedToDecodeBody _ ->
            Effect.httpErrorToString error



-- ADDRESSES


type Target
    = VideoTarget YouTube.Types.VideoId
    | ChannelTarget YouTube.Types.ChannelId


{-| The address of a video's page on its site, which `target` reads back.
-}
videoAddress : YouTube.Types.VideoId -> String
videoAddress videoId =
    case videoId of
        YouTube.Types.YouTubeVideo id ->
            "https://www.youtube.com/watch?v=" ++ id

        YouTube.Types.VimeoVideo id ->
            "https://vimeo.com/" ++ id

        YouTube.Types.BilibiliVideo id ->
            "https://www.bilibili.com/video/" ++ id


{-| What an address on YouTube, Vimeo or bilibili leads to; Nothing for any other.
-}
target : String -> Maybe Target
target url =
    let
        address : String
        address =
            [ "https://", "http://", "www.", "m.", "music." ] |> List.foldl dropPrefix (String.trim url)

        ( beforeQuery, query ) =
            case String.split "?" (String.split "#" address |> List.head |> Maybe.withDefault "") of
                before :: after ->
                    ( before, String.split "&" (String.join "?" after) )

                [] ->
                    ( "", [] )

        path : List String
        path =
            String.split "/" beforeQuery |> List.filter (\part -> part /= "")

        parameter : String -> Maybe String
        parameter name =
            List.filter (String.startsWith (name ++ "=")) query
                |> List.head
                |> Maybe.map (String.dropLeft (String.length name + 1))

        video : String -> Maybe Target
        video id =
            if isVideoId id then
                Just (VideoTarget (YouTube.Types.YouTubeVideo id))

            else
                Nothing
    in
    case path of
        "youtu.be" :: id :: _ ->
            video id

        [ "youtube.com", "watch" ] ->
            parameter "v" |> Maybe.andThen video

        "youtube.com" :: "channel" :: id :: _ ->
            Just (ChannelTarget (YouTube.Types.YouTubeChannel id))

        "youtube.com" :: kind :: id :: _ ->
            if List.member kind [ "shorts", "embed", "live", "v" ] then
                video id

            else
                Nothing

        "bilibili.com" :: "video" :: id :: _ ->
            if String.startsWith "BV" id && String.all Char.isAlphaNum id then
                Just (VideoTarget (YouTube.Types.BilibiliVideo id))

            else
                Nothing

        "player.vimeo.com" :: "video" :: id :: _ ->
            vimeoVideo id (parameter "h")

        "vimeo.com" :: rest ->
            vimeoTarget rest

        _ ->
            Nothing


{-| What comes after vimeo.com/: a video's number, maybe with its key or behind a channel's name, or a channel's.
-}
vimeoTarget : List String -> Maybe Target
vimeoTarget path =
    let
        channel : String -> Maybe Target
        channel name =
            Just (ChannelTarget (YouTube.Types.VimeoChannel name))
    in
    case path of
        [ "channels", name ] ->
            channel ("channels/" ++ name)

        [ "channels", _, id ] ->
            vimeoVideo id Nothing

        [ name ] ->
            if String.all Char.isDigit name then
                vimeoVideo name Nothing

            else
                channel name

        [ first, second ] ->
            if String.all Char.isDigit first then
                vimeoVideo first (Just second)

            else if second == "videos" then
                channel first

            else
                Nothing

        _ ->
            Nothing


vimeoVideo : String -> Maybe String -> Maybe Target
vimeoVideo id key =
    if not (String.isEmpty id) && String.all Char.isDigit id then
        (case key of
            Just known ->
                id ++ "/" ++ known

            Nothing ->
                id
        )
            |> YouTube.Types.VimeoVideo
            |> VideoTarget
            |> Just

    else
        Nothing


isVideoId : String -> Bool
isVideoId id =
    String.length id == 11 && String.all (\char -> Char.isAlphaNum char || char == '-' || char == '_') id


dropPrefix : String -> String -> String
dropPrefix prefix string =
    if String.startsWith prefix string then
        String.dropLeft (String.length prefix) string

    else
        string



-- PAGES


{-| Search results, or more of any list.
-}
decodePage : Json.Decode.Decoder Page
decodePage =
    parts |> Json.Decode.map toPage


toPage : List Part -> Page
toPage found =
    { items =
        List.filterMap
            (\part ->
                case part of
                    ItemPart item ->
                        Just item

                    MorePart _ ->
                        Nothing
            )
            found
    , more =
        List.filterMap
            (\part ->
                case part of
                    ItemPart _ ->
                        Nothing

                    MorePart more ->
                        Just more
            )
            found
            |> List.reverse
            |> List.head
    }


{-| A channel and its newest videos. In its own page's list a video doesn't say whose it is.
-}
decodeChannel : Json.Decode.Decoder ( Channel, Page )
decodeChannel =
    Json.Decode.map2
        (\channel page -> ( channel, { page | items = List.map (videoFrom channel) page.items } ))
        (Json.Decode.at [ "metadata", "channelMetadataRenderer" ]
            (Json.Decode.map4 Channel
                youTubeChannelId
                (Json.Decode.field "title" Json.Decode.string)
                (optional (Json.Decode.field "description" Json.Decode.string) "")
                (optional (Json.Decode.field "avatar" decodeAvatar) "")
            )
        )
        decodePage


{-| Only the picture of a channel, from its page.
-}
decodeChannelAvatar : Json.Decode.Decoder String
decodeChannelAvatar =
    Json.Decode.at [ "metadata", "channelMetadataRenderer", "avatar" ] decodeAvatar


{-| The address of a channel's picture, from the sizes of it that an answer lists: any size can be asked for, so which one
doesn't matter.
-}
decodeAvatar : Json.Decode.Decoder String
decodeAvatar =
    Json.Decode.field "thumbnails" (Json.Decode.index 0 (Json.Decode.field "url" Json.Decode.string))
        |> Json.Decode.map avatarAddress


{-| YouTube's channel pictures say in their address how big they are to be ("=s176-c-k..."): this asks for the size the app
draws. Some addresses come without "https:".
-}
avatarAddress : String -> String
avatarAddress address =
    let
        whole : String
        whole =
            if String.startsWith "//" address then
                "https:" ++ address

            else
                address
    in
    case String.split "=s" whole of
        [ start, options ] ->
            start ++ "=" ++ String.join "-" ("s88" :: List.drop 1 (String.split "-" options))

        _ ->
            whole


{-| A video in a channel's own list, which is that channel's.
-}
videoFrom : Channel -> Item -> Item
videoFrom channel item =
    case item of
        VideoItem video ->
            VideoItem { video | channel = channel.name, channelId = Just channel.id }

        ChannelItem _ ->
            item


youTubeChannelId : Json.Decode.Decoder YouTube.Types.ChannelId
youTubeChannelId =
    Json.Decode.field "externalId" Json.Decode.string |> Json.Decode.map YouTube.Types.YouTubeChannel


{-| The videos beside a video, and the channel it is by, if the answer says.
-}
decodeRelated : Json.Decode.Decoder ( Maybe Channel, Page )
decodeRelated =
    Json.Decode.map2 Tuple.pair
        (optional
            (Json.Decode.at [ "contents", "twoColumnWatchNextResults", "results", "results", "contents" ]
                (Json.Decode.list
                    (Json.Decode.maybe
                        (Json.Decode.at [ "videoSecondaryInfoRenderer", "owner", "videoOwnerRenderer" ] decodeOwner)
                    )
                )
                |> Json.Decode.map (\owners -> List.filterMap identity owners |> List.head)
            )
            Nothing
        )
        (Json.Decode.at [ "contents", "twoColumnWatchNextResults", "secondaryResults" ] decodePage)


{-| The channel under a video.
-}
decodeOwner : Json.Decode.Decoder Channel
decodeOwner =
    Json.Decode.map4 Channel
        (Json.Decode.at [ "navigationEndpoint", "browseEndpoint", "browseId" ] Json.Decode.string
            |> Json.Decode.map YouTube.Types.YouTubeChannel
        )
        (Json.Decode.field "title" decodeText)
        (optional (Json.Decode.field "subscriberCountText" decodeText) "")
        (optional (Json.Decode.field "thumbnail" decodeAvatar) "")


type Part
    = ItemPart Item
    | MorePart String


{-| SkipHaltCheck: the JSON it reads has only so many boxes inside each other.

Finds the videos and channels in an answer. They are deep inside, in boxes that differ from page to page and change now and
then, so this looks in all boxes of the known kinds, and skips the rest (ads, playlists...).
-}
parts : Json.Decode.Decoder (List Part)
parts =
    Json.Decode.oneOf
        [ Json.Decode.list (Json.Decode.lazy (\_ -> parts)) |> Json.Decode.map List.concat
        , Json.Decode.keyValuePairs Json.Decode.value
            |> Json.Decode.map
                (List.concatMap
                    (\( name, value ) ->
                        (if name == "videoRenderer" then
                            Json.Decode.map (\video -> [ ItemPart (VideoItem video) ]) decodeVideo

                         else if name == "lockupViewModel" then
                            Json.Decode.map (\video -> [ ItemPart (VideoItem video) ]) decodeLockup

                         else if name == "shortsLockupViewModel" then
                            Json.Decode.map (\video -> [ ItemPart (VideoItem video) ]) decodeShort

                         else if name == "channelRenderer" then
                            Json.Decode.map (\channel -> [ ItemPart (ChannelItem channel) ]) decodeFoundChannel

                         else if name == "continuationItemRenderer" then
                            Json.Decode.map (\more -> [ MorePart more ])
                                (Json.Decode.at
                                    [ "continuationEndpoint", "continuationCommand", "token" ]
                                    Json.Decode.string
                                )

                         else if List.member name boxes then
                            parts

                         else
                            Json.Decode.succeed []
                        )
                            |> (\decoder -> Json.Decode.decodeValue decoder value |> Result.withDefault [])
                    )
                )
        , Json.Decode.succeed []
        ]


boxes : List String
boxes =
    [ "contents"
    , "content"
    , "twoColumnSearchResultsRenderer"
    , "primaryContents"
    , "sectionListRenderer"
    , "itemSectionRenderer"
    , "gridShelfViewModel"
    , "twoColumnBrowseResultsRenderer"
    , "tabs"
    , "tabRenderer"
    , "richGridRenderer"
    , "richItemRenderer"
    , "secondaryResults"
    , "results"
    , "onResponseReceivedCommands"
    , "onResponseReceivedActions"
    , "onResponseReceivedEndpoints"
    , "appendContinuationItemsAction"
    , "continuationItems"
    ]


decodeVideo : Json.Decode.Decoder Video
decodeVideo =
    Json.Decode.map8
        (\id title channel channelId length views age isShort ->
            { id = YouTube.Types.YouTubeVideo id
            , title = title
            , channel = channel
            , channelId = Maybe.map YouTube.Types.YouTubeChannel channelId
            , thumbnail = thumbnailUrl id
            , length = length
            , views = views
            , age = age
            , isShort = isShort
            }
        )
        (Json.Decode.field "videoId" Json.Decode.string)
        (Json.Decode.field "title" decodeText)
        (optional (Json.Decode.field "ownerText" decodeText) "")
        (Json.Decode.maybe
            (Json.Decode.oneOf
                [ Json.Decode.at [ "ownerText", "runs" ]
                    (Json.Decode.index
                        0
                        (Json.Decode.at [ "navigationEndpoint", "browseEndpoint", "browseId" ] Json.Decode.string)
                    )

                -- A video that channels made together has only its first channel here.
                , Json.Decode.at
                    [ "channelThumbnailSupportedRenderers"
                    , "channelThumbnailWithLinkRenderer"
                    , "navigationEndpoint"
                    , "browseEndpoint"
                    , "browseId"
                    ]
                    Json.Decode.string
                ]
            )
        )
        (optional (Json.Decode.field "lengthText" decodeText) "")
        (optional (Json.Decode.field "viewCountText" decodeText) "")
        (optional (Json.Decode.field "publishedTimeText" decodeText) "" |> Json.Decode.map Ago)
        -- A Short among the results leads to the player for Shorts.
        (optional
            (Json.Decode.at [ "navigationEndpoint", "reelWatchEndpoint" ] (Json.Decode.succeed True))
            False
        )


{-| An entry of a shelf of Shorts. It doesn't say whose it is, but the id of its channel is in what the player for Shorts
is opened with.
-}
decodeShort : Json.Decode.Decoder Video
decodeShort =
    Json.Decode.map4
        (\id title details channelId ->
            let
                -- "45M views · 3y ago"
                split : List String
                split =
                    String.split " · " details
            in
            { id = YouTube.Types.YouTubeVideo id
            , title = title
            , channel = ""
            , channelId = channelId
            , thumbnail = thumbnailUrl id
            , length = ""
            , views = List.head split |> Maybe.withDefault ""
            , age = Ago (List.drop 1 split |> List.head |> Maybe.withDefault "")
            , isShort = True
            }
        )
        (Json.Decode.at [ "onTap", "innertubeCommand", "reelWatchEndpoint", "videoId" ] Json.Decode.string)
        (Json.Decode.at [ "overlayMetadata", "primaryText" ] decodeText)
        (optional
            (Json.Decode.at [ "overlayMetadata", "secondRow", "metadataParts" ]
                (Json.Decode.index 0 (Json.Decode.at [ "text" ] decodeText))
            )
            ""
        )
        (optional
            (Json.Decode.at [ "onTap", "innertubeCommand", "reelWatchEndpoint", "params" ] Json.Decode.string
                |> Json.Decode.map shortChannelId
            )
            Nothing
        )


{-| The channel's id in a Short's `params`: base64 of a protocol buffer in which field 23 is that id, 24 characters.
-}
shortChannelId : String -> Maybe YouTube.Types.ChannelId
shortChannelId params =
    String.replace "%3D" "=" params
        |> Base64.toBytes
        |> Maybe.andThen
            (\bytes ->
                Bytes.Decode.decode
                    (Bytes.Decode.loop ( Bytes.width bytes, [] )
                        (\( left, found ) ->
                            if left <= 0 then
                                Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse found))

                            else
                                Bytes.Decode.map
                                    (\byte -> Bytes.Decode.Loop ( left - 1, byte :: found ))
                                    Bytes.Decode.unsignedInt8
                        )
                    )
                    bytes
            )
        |> Maybe.andThen channelIdIn


channelIdIn : List Int -> Maybe YouTube.Types.ChannelId
channelIdIn bytes =
    case bytes of
        -- Field 23, a text of 24 bytes.
        0xBA :: 0x01 :: 0x18 :: after ->
            let
                id : String
                id =
                    List.take 24 after |> List.map Char.fromCode |> String.fromList
            in
            if String.length id == 24 && String.startsWith "UC" id then
                Just (YouTube.Types.YouTubeChannel id)

            else
                Nothing

        _ :: after ->
            channelIdIn after

        [] ->
            Nothing


{-| The newer kind of entry. It has rows of texts: in some lists the channel's name first, and then how many views and how long ago.
-}
decodeLockup : Json.Decode.Decoder Video
decodeLockup =
    let
        metadata : List String -> Json.Decode.Decoder a -> Json.Decode.Decoder a
        metadata path =
            Json.Decode.at ([ "metadata", "lockupMetadataViewModel" ] ++ path)

        rows : Json.Decode.Decoder (List (List String))
        rows =
            optional
                (metadata [ "metadata", "contentMetadataViewModel", "metadataRows" ]
                    (Json.Decode.list
                        (optional
                            (Json.Decode.field "metadataParts"
                                (Json.Decode.list
                                    (Json.Decode.map2 (\text label -> String.trim (spelledOut text label))
                                        (optional (Json.Decode.field "text" decodeText) "")
                                        (optional (Json.Decode.field "accessibilityLabel" Json.Decode.string) "")
                                    )
                                )
                            )
                            []
                        )
                    )
                )
                []

        -- "5.8M" is a number of views, as its label says.
        spelledOut : String -> String -> String
        spelledOut text label =
            if String.endsWith "views" label && not (String.contains "view" text) then
                text ++ " views"

            else
                text
    in
    Json.Decode.field "contentType" Json.Decode.string
        |> Json.Decode.andThen
            (\kind ->
                if kind == "LOCKUP_CONTENT_TYPE_VIDEO" then
                    Json.Decode.map5
                        (\id title rowsFound length channelId ->
                            let
                                details : List String
                                details =
                                    List.reverse rowsFound |> List.head |> Maybe.withDefault []
                            in
                            { id = YouTube.Types.YouTubeVideo id
                            , thumbnail = thumbnailUrl id
                            , title = title
                            , channel =
                                if List.length rowsFound > 1 then
                                    List.head rowsFound |> Maybe.andThen List.head |> Maybe.withDefault ""

                                else
                                    ""
                            , channelId = Maybe.map YouTube.Types.YouTubeChannel channelId
                            , length = length
                            , views = List.head details |> Maybe.withDefault ""
                            , age = Ago (List.drop 1 details |> List.head |> Maybe.withDefault "")
                            , isShort = False
                            }
                        )
                        (Json.Decode.field "contentId" Json.Decode.string)
                        (metadata [ "title" ] decodeText)
                        rows
                        (optional lockupLength "")
                        (Json.Decode.maybe
                            (metadata
                                [ "image"
                                , "decoratedAvatarViewModel"
                                , "rendererContext"
                                , "commandContext"
                                , "onTap"
                                , "innertubeCommand"
                                , "browseEndpoint"
                                , "browseId"
                                ]
                                Json.Decode.string
                            )
                        )

                else
                    Json.Decode.fail "it isn't a video"
            )


{-| It is in a badge over the picture.
-}
lockupLength : Json.Decode.Decoder String
lockupLength =
    Json.Decode.at [ "contentImage", "thumbnailViewModel", "overlays" ]
        (Json.Decode.list
            (optional
                (Json.Decode.at [ "thumbnailBottomOverlayViewModel", "badges" ]
                    (Json.Decode.list
                        (optional (Json.Decode.at [ "thumbnailBadgeViewModel", "text" ] Json.Decode.string) "")
                    )
                )
                []
            )
        )
        |> Json.Decode.map
            (\texts -> List.concat texts |> List.filter (\text -> text /= "") |> List.head |> Maybe.withDefault "")


decodeFoundChannel : Json.Decode.Decoder Channel
decodeFoundChannel =
    Json.Decode.map4 Channel
        (Json.Decode.field "channelId" Json.Decode.string |> Json.Decode.map YouTube.Types.YouTubeChannel)
        (Json.Decode.field "title" decodeText)
        -- For a channel with a handle this is its subscribers.
        (optional (Json.Decode.field "videoCountText" decodeText) "")
        (optional (Json.Decode.field "thumbnail" decodeAvatar) "")


{-| The ways YouTube writes a text.
-}
decodeText : Json.Decode.Decoder String
decodeText =
    Json.Decode.oneOf
        [ Json.Decode.field "simpleText" Json.Decode.string
        , Json.Decode.field "content" Json.Decode.string
        , Json.Decode.field "runs" (Json.Decode.list (Json.Decode.field "text" Json.Decode.string))
            |> Json.Decode.map String.concat
        ]


optional : Json.Decode.Decoder a -> a -> Json.Decode.Decoder a
optional decoder default =
    Json.Decode.oneOf [ decoder, Json.Decode.succeed default ]



-- A VIDEO


{-| What a video is and its streams, or why it can't be played.
-}
decodeInfo : Json.Decode.Decoder (Result String Info)
decodeInfo =
    Json.Decode.map2 Tuple.pair
        (Json.Decode.at [ "playabilityStatus", "status" ] Json.Decode.string)
        (optional (Json.Decode.at [ "playabilityStatus", "reason" ] Json.Decode.string) "")
        |> Json.Decode.andThen
            (\( status, reason ) ->
                if status == "OK" then
                    Json.Decode.map3
                        (\details isLive formats ->
                            let
                                pictures : List Format
                                pictures =
                                    List.filterMap
                                        (\( mimeType, format ) ->
                                            if String.startsWith "video/mp4; codecs=\"avc1" mimeType then
                                                Just format

                                            else
                                                Nothing
                                        )
                                        formats
                                        |> List.sortBy (\format -> ( -format.lines, -format.framesPerSecond ))

                                sounds : List Format
                                sounds =
                                    List.filterMap
                                        (\( mimeType, format ) ->
                                            -- AAC-LC. The other AAC (mp4a.40.5) would play with its high tones missing.
                                            if String.startsWith "audio/mp4; codecs=\"mp4a.40.2" mimeType then
                                                Just format

                                            else
                                                Nothing
                                        )
                                        formats
                            in
                            if isLive then
                                Err "It is live now, which can't be played here yet."

                            else
                                case ( pictures, sounds ) of
                                    ( _ :: _, sound :: _ ) ->
                                        Ok (details pictures sound)

                                    _ ->
                                        Err "YouTube gave no version of it that can be played here."
                        )
                        (Json.Decode.field "videoDetails" decodeDetails)
                        (optional (Json.Decode.at [ "videoDetails", "isLive" ] Json.Decode.bool) False)
                        (optional
                            (Json.Decode.at
                                [ "streamingData", "adaptiveFormats" ]
                                (Json.Decode.list (Json.Decode.maybe decodeFormat)
                                    |> Json.Decode.map (List.filterMap identity)
                                )
                            )
                            []
                        )

                else if String.isEmpty reason then
                    Json.Decode.succeed (Err ("YouTube says " ++ status ++ "."))

                else
                    Json.Decode.succeed (Err ("YouTube says: " ++ reason))
            )


decodeDetails : Json.Decode.Decoder (List Format -> Format -> Info)
decodeDetails =
    Json.Decode.map6
        (\title channel ( channelId, thumbnail ) description views seconds2 formats sound ->
            Info title channel channelId thumbnail description views seconds2 formats sound
        )
        (Json.Decode.field "title" Json.Decode.string)
        (Json.Decode.field "author" Json.Decode.string)
        (Json.Decode.map2 (\channelId id -> ( Just (YouTube.Types.YouTubeChannel channelId), thumbnailUrl id ))
            (Json.Decode.field "channelId" Json.Decode.string)
            (optional (Json.Decode.field "videoId" Json.Decode.string) "")
        )
        (optional (Json.Decode.field "shortDescription" Json.Decode.string) "")
        (optional (Json.Decode.field "viewCount" decodeStringInt) 0)
        (optional (Json.Decode.field "lengthSeconds" decodeStringInt) 0)


decodeFormat : Json.Decode.Decoder ( String, Format )
decodeFormat =
    Json.Decode.map6
        (\mimeType width height framesPerSecond url end ->
            ( mimeType
            , { lines = min width height
              , framesPerSecond = framesPerSecond
              , source = OneFile { url = url, headers = [ ( "User-Agent", streamsClient.userAgent ) ], start = end + 1 }
              }
            )
        )
        (Json.Decode.field "mimeType" Json.Decode.string)
        (optional (Json.Decode.field "width" Json.Decode.int) 0)
        (optional (Json.Decode.field "height" Json.Decode.int) 0)
        (optional (Json.Decode.field "fps" Json.Decode.int) 0)
        (Json.Decode.field "url" Json.Decode.string)
        (Json.Decode.at [ "indexRange", "end" ] decodeStringInt)


{-| Numbers come as texts.
-}
decodeStringInt : Json.Decode.Decoder Int
decodeStringInt =
    Json.Decode.string
        |> Json.Decode.andThen
            (\string ->
                case String.toInt string of
                    Just int ->
                        Json.Decode.succeed int

                    Nothing ->
                        Json.Decode.fail "it isn't a number"
            )



-- FEEDS


{-| The videos of a channel's feed, the newest first.
-}
parseFeed : String -> List Video
parseFeed xml =
    case String.split "<entry>" xml of
        channel :: entries ->
            List.filterMap (feedVideo (inside "name" channel)) entries

        [] ->
            []


feedVideo : String -> String -> Maybe Video
feedVideo channel entry =
    let
        id : String
        id =
            inside "yt:videoId" entry
    in
    if isVideoId id then
        Just
            { id = YouTube.Types.YouTubeVideo id
            , thumbnail = thumbnailUrl id
            , title = inside "title" entry
            , channel = channel
            , channelId = Just (YouTube.Types.YouTubeChannel (inside "yt:channelId" entry))
            , length = ""
            , views =
                case String.split "<media:statistics views=\"" entry of
                    _ :: after :: _ ->
                        String.split "\"" after
                            |> List.head
                            |> Maybe.andThen String.toInt
                            |> Maybe.map viewsText
                            |> Maybe.withDefault ""

                    _ ->
                        ""
            , age = inside "published" entry |> seconds |> Maybe.map At |> Maybe.withDefault (Ago "")
            , -- The feed gives a Short the address of the player for Shorts.
              isShort = String.contains "href=\"https://www.youtube.com/shorts/" entry
            }

    else
        Nothing


{-| The text of the first element with this name, which has no attributes.
-}
inside : String -> String -> String
inside name xml =
    case String.split ("<" ++ name ++ ">") xml of
        _ :: after :: _ ->
            String.split ("</" ++ name ++ ">") after
                |> List.head
                |> Maybe.withDefault ""
                |> HtmlParser.parse
                |> HtmlParser.textContent

        _ ->
            ""


{-| A time such as "2026-11-24T17:49:58+00:00", which feeds always give in UTC, in seconds since 1970.
-}
seconds : String -> Maybe Int
seconds text =
    let
        number : Int -> Maybe Int
        number start =
            String.toInt (String.slice start (start + 2) text)
    in
    Maybe.map4
        (\day hour minute second ->
            -- 719163 is 1 January 1970 counted the way `Date.toRataDie` counts.
            (Date.toRataDie day - 719163) * 86400 + hour * 3600 + minute * 60 + second
        )
        (Date.fromIsoString (String.left 10 text) |> Result.toMaybe)
        (number 11)
        (number 14)
        (number 17)


{-| As YouTube shortens it: "1.2K views".
-}
viewsText : Int -> String
viewsText count =
    let
        short : Int -> String -> String
        short unit letter =
            if count < 10 * unit then
                String.fromFloat (toFloat (count * 10 // unit) / 10) ++ letter ++ " views"

            else
                String.fromInt (count // unit) ++ letter ++ " views"
    in
    if count < 1000 then
        String.fromInt count ++ " views"

    else if count < 1000000 then
        short 1000 "K"

    else if count < 1000000000 then
        short 1000000 "M"

    else
        short 1000000000 "B"
