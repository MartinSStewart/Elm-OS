module HackerNews.Url exposing (Url(..), toHttpUrl)

{-| Everything the Hacker News app asks servers for (see HttpUrl).
-}

import HackerNews.Types
import HttpUrl exposing (HttpUrl)


type Url
    = TopPosts
    | -- A later page of them, from 2 up.
      MorePosts Int
    | Post HackerNews.Types.PostId


toHttpUrl : Url -> HttpUrl
toHttpUrl url =
    HttpUrl.on
        [ "news.ycombinator.com" ]
        (case url of
            TopPosts ->
                "https://news.ycombinator.com/"

            MorePosts page ->
                "https://news.ycombinator.com/?p=" ++ String.fromInt page

            Post (HackerNews.Types.PostId id) ->
                "https://news.ycombinator.com/item?id=" ++ id
        )
