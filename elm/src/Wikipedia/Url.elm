module Wikipedia.Url exposing (Url(..), toHttpUrl)

{-| Everything the Wikipedia app asks servers for (see HttpUrl).
-}

import HttpUrl exposing (HttpUrl)


type Url
    = Search String
    | RandomArticle
    | -- By its path: the last part of its address, percent-encoded.
      Article String
    | -- By its address on the article's page.
      Picture String


toHttpUrl : Url -> HttpUrl
toHttpUrl url =
    HttpUrl.on
        [ "en.wikipedia.org", "wikimedia.org", "*.wikimedia.org" ]
        (case url of
            Search query ->
                api ++ "&action=query&generator=search&gsrlimit=20&prop=description&gsrsearch=" ++ HttpUrl.encode query

            RandomArticle ->
                api ++ "&action=query&list=random&rnnamespace=0&rnlimit=1"

            Article path ->
                api ++ "&action=parse&prop=text&redirects=1&disableeditsection=1&disabletoc=1&page=" ++ path

            Picture address ->
                address
        )


api : String
api =
    "https://en.wikipedia.org/w/api.php?format=json&formatversion=2"
