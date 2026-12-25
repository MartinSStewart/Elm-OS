module GameBoy.Url exposing (Url(..), toHttpUrl)

{-| Everything the Game Boy app asks servers for (see HttpUrl).
-}

import HttpUrl exposing (HttpUrl)


type Url
    = -- A page of Homebrew Hub's games, from 1 up.
      Catalogue Int
    | -- A game or a screenshot of Homebrew Hub's, by its address.
      HomebrewHub String
    | TypedGame HttpUrl.Typed


toHttpUrl : Url -> HttpUrl
toHttpUrl url =
    case url of
        Catalogue page ->
            HttpUrl.on
                [ "hh3.gbdev.io" ]
                ("https://hh3.gbdev.io/api/search?platform=GB&typetag=game&results=100&page=" ++ String.fromInt page)

        HomebrewHub address ->
            HttpUrl.on [ "hh3.gbdev.io" ] address

        TypedGame address ->
            HttpUrl.fromTyped address
