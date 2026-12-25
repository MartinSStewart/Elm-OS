module Chess.Url exposing (Url(..), toHttpUrl)

{-| Everything the Chess app asks servers for (see HttpUrl), but for what Lichess streams (Chess.Stream).
-}

import HttpUrl exposing (HttpUrl)


type Url
    = -- A path of Lichess's API: "/api/account".
      Lichess String


toHttpUrl : Url -> HttpUrl
toHttpUrl (Lichess path) =
    HttpUrl.on [ "lichess.org" ] ("https://lichess.org" ++ path)
