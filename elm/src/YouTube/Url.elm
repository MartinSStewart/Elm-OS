module YouTube.Url exposing (Url(..), toHttpUrl)

{-| Everything the YouTube app asks servers for (see HttpUrl).
-}

import HttpUrl exposing (HttpUrl)


type Url
    = -- One of the endpoints YouTube's website and apps use. What is asked is in the body.
      YouTubeApi String
    | -- A channel's newest videos, by its id.
      YouTubeFeed String
    | -- A video's number, maybe with "/" and its key.
      VimeoVideo String
    | -- The newest videos of a channel or a person, by name.
      VimeoFeed String
    | -- A path of bilibili's API: "web-interface/popular".
      Bilibili String
    | -- A picture or part of a video, by the address one of the sites gave.
      Media String


toHttpUrl : Url -> HttpUrl
toHttpUrl url =
    case url of
        YouTubeApi endpoint ->
            HttpUrl.on [ "www.youtube.com" ] ("https://www.youtube.com/youtubei/v1/" ++ endpoint ++ "?prettyPrint=false")

        YouTubeFeed channelId ->
            HttpUrl.on [ "www.youtube.com" ] ("https://www.youtube.com/feeds/videos.xml?channel_id=" ++ channelId)

        VimeoVideo id ->
            HttpUrl.on
                [ "player.vimeo.com" ]
                (case String.split "/" id of
                    [ number, key ] ->
                        "https://player.vimeo.com/video/" ++ number ++ "?h=" ++ key

                    _ ->
                        "https://player.vimeo.com/video/" ++ id
                )

        VimeoFeed name ->
            HttpUrl.on [ "vimeo.com" ] ("https://vimeo.com/" ++ name ++ "/videos/rss")

        Bilibili path ->
            HttpUrl.on [ "api.bilibili.com" ] ("https://api.bilibili.com/x/" ++ path)

        Media address ->
            HttpUrl.on mediaServers address


mediaServers : List String
mediaServers =
    [ -- YouTube's
      "i.ytimg.com"
    , "*.googlevideo.com"

    -- Vimeo's
    , "*.vimeocdn.com"

    -- bilibili's
    , "*.hdslb.com"
    , "*.biliimg.com"
    , "*.bilivideo.com"
    , "*.bilivideo.cn"

    -- Both of the last two's
    , "*.akamaized.net"
    ]
