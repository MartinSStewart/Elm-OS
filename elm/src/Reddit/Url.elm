module Reddit.Url exposing (Url(..), toHttpUrl)

{-| Everything the Reddit app asks servers for (see HttpUrl).
-}

import HttpUrl exposing (HttpUrl)
import Reddit.Api


type Url
    = -- Who is logged in.
      Me
    | -- A screen's JSON, after this item of the last listing if it is for the next page.
      Posts Reddit.Api.Screen (Maybe String)
    | -- By the address in Reddit's answer.
      Picture String


toHttpUrl : Url -> HttpUrl
toHttpUrl url =
    case url of
        Me ->
            HttpUrl.on [ "old.reddit.com" ] (host ++ "/api/me.json?raw_json=1")

        Posts screen after ->
            HttpUrl.on [ "old.reddit.com" ] (screenAddress screen after)

        Picture address ->
            HttpUrl.on [ "*.redd.it", "*.redditmedia.com" ] address


host : String
host =
    "https://old.reddit.com"


pageSize : Int
pageSize =
    25


screenAddress : Reddit.Api.Screen -> Maybe String -> String
screenAddress screen after =
    case screen of
        Reddit.Api.ListingScreen listing sort ->
            let
                sortName : String
                sortName =
                    case sort of
                        Reddit.Api.Hot ->
                            "hot"

                        Reddit.Api.New ->
                            "new"

                        Reddit.Api.Top ->
                            "top"

                prefix : String
                prefix =
                    case listing of
                        Reddit.Api.Home ->
                            ""

                        Reddit.Api.Popular ->
                            "/r/popular"

                        Reddit.Api.Subreddit name ->
                            "/r/" ++ name
            in
            host
                ++ prefix
                ++ "/"
                ++ sortName
                ++ ".json?raw_json=1&limit="
                ++ String.fromInt pageSize
                ++ (case sort of
                        Reddit.Api.Top ->
                            "&t=week"

                        Reddit.Api.Hot ->
                            ""

                        Reddit.Api.New ->
                            ""
                   )
                ++ (case after of
                        Just name ->
                            "&after=" ++ name

                        Nothing ->
                            ""
                   )

        Reddit.Api.ThreadScreen path ->
            host ++ path ++ ".json?raw_json=1&limit=200&depth=8"
