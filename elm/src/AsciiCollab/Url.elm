module AsciiCollab.Url exposing (Url(..), toHttpUrl)

{-| Everything the ascii-collab app asks servers for (see HttpUrl).
-}

import HttpUrl exposing (HttpUrl)


type Url
    = Server


toHttpUrl : Url -> HttpUrl
toHttpUrl Server =
    HttpUrl.on [ "ascii-collab.app" ] "wss://ascii-collab.app/_w"
