module Music.Url exposing (Url(..), toHttpUrl)

{-| Everything the Music app asks servers for (see HttpUrl).
-}

import HttpUrl exposing (HttpUrl)


type Url
    = Search String
    | -- An album's songs, by its identifier.
      Album String
    | -- A song of the Internet Archive's, by its address.
      Song String
    | TypedSong HttpUrl.Typed


toHttpUrl : Url -> HttpUrl
toHttpUrl url =
    case url of
        Search words ->
            HttpUrl.on [ "archive.org" ] (searchAddress words)

        Album identifier ->
            HttpUrl.on [ "archive.org" ] ("https://archive.org/metadata/" ++ HttpUrl.encode identifier)

        Song address ->
            HttpUrl.on [ "archive.org" ] address

        TypedSong address ->
            HttpUrl.fromTyped address


{-| Albums with these words in them, the most downloaded first. With no words, all of them.
-}
searchAddress : String -> String
searchAddress words =
    let
        -- Only letters, digits and spaces, so that what is typed can't change the query.
        cleaned : String
        cleaned =
            String.map
                (\char ->
                    if Char.isAlphaNum char || Char.toCode char > 127 then
                        char

                    else
                        ' '
                )
                words
                |> String.words
                |> List.filter (\word -> word /= "AND" && word /= "OR" && word /= "NOT")
                |> String.join " "

        query : String
        query =
            "mediatype:audio AND collection:netlabels AND licenseurl:*creativecommons*"
                ++ (if String.isEmpty cleaned then
                        ""

                    else
                        " AND (" ++ cleaned ++ ")"
                   )
    in
    "https://archive.org/advancedsearch.php?q="
        ++ HttpUrl.encode query
        ++ "&fl%5B%5D=identifier&fl%5B%5D=title&fl%5B%5D=creator&fl%5B%5D=licenseurl&sort%5B%5D=downloads+desc&rows=40&output=json"
