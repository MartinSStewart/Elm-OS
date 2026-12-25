module WebViewer.Url exposing (Url(..), toHttpUrl)

{-| Everything the Web viewer asks servers for (see HttpUrl): any page, and the pictures on it.
-}

import HttpUrl exposing (HttpUrl)


type Url
    = Page String
    | Picture String


toHttpUrl : Url -> HttpUrl
toHttpUrl url =
    case url of
        Page address ->
            HttpUrl.anywhere address

        Picture address ->
            HttpUrl.anywhere address
