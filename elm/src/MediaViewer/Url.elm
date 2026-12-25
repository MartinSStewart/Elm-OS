module MediaViewer.Url exposing (Url(..), toHttpUrl)

{-| Everything the Media viewer asks servers for (see HttpUrl).
-}

import HttpUrl exposing (HttpUrl)


type Url
    = -- One of the films to start with, by its address.
      Film String
    | TypedVideo HttpUrl.Typed
    | -- A link to a video that was clicked in some app. Main makes these.
      LinkedVideo HttpUrl


toHttpUrl : Url -> HttpUrl
toHttpUrl url =
    case url of
        Film address ->
            HttpUrl.on [ "archive.org" ] address

        TypedVideo address ->
            HttpUrl.fromTyped address

        LinkedVideo address ->
            address
